#!/usr/bin/env python3
"""Isolated release-build browser check; never uses a personal browser/profile."""
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import os
import re
import wave
from pathlib import Path
import shutil
import sys
import tempfile
import time
from threading import Thread

from playwright.sync_api import sync_playwright, expect
from build_web_cache import generate


class QuietHandler(SimpleHTTPRequestHandler):
    def log_message(self, *_):
        pass


def wait_until(page, predicate, timeout=45):
    # wait_for_function evaluates its string with page-world eval, which our
    # production CSP deliberately forbids. Poll via the automation protocol.
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if page.evaluate(predicate):
            return
        page.wait_for_timeout(100)
    detail = page.evaluate('''async () => ({url:location.href,
      status:document.getElementById('offline-status')?.textContent,
      detail:document.getElementById('offline-detail')?.outerHTML,
      caches:await caches.keys()})''')
    raise AssertionError('Browser condition did not become true: ' + str(detail))


def check_leisure(page, context, url, root):
    # Observe actual media playback, including detached HTMLAudioElements.
    probe = '''() => {
      window.__amidAudio=[];
      const play=HTMLMediaElement.prototype.play;
      HTMLMediaElement.prototype.play=function(...args) {
        if(!window.__amidAudio.includes(this)) window.__amidAudio.push(this);
        return play.apply(this,args);
      };
    }'''
    context.add_init_script('(' + probe + ')()')
    page.evaluate(probe)

    def semantics():
        expect(page.locator('#startup')).to_have_js_property('hidden', True)
        placeholder = page.locator('flt-semantics-placeholder')
        if placeholder.count():
            placeholder.dispatch_event('click')

    def leisure():
        page.get_by_role('tab', name='Дозвілля', exact=True).click(force=True)
        expect(page.get_by_role('tab', name='Ігри', exact=True)).to_be_visible()
        page.wait_for_timeout(350)

    def reveal(name):
        target = page.get_by_role('button', name=re.compile('^' + re.escape(name)))
        for _ in range(30):
            if target.count() and target.is_visible():
                return target
            page.mouse.move(190, 580)
            page.mouse.wheel(0, 400)
            page.wait_for_timeout(100)
        raise AssertionError('Unreachable game: ' + name)

    semantics()
    leisure()
    for name in ['Хрестики-нулики', 'Знайди пари', '2048', 'Сапер', 'П’ятнашки',
                 'Судоку', 'Змійка', 'Повтори ритм', 'Вимкни світло', 'Вгадай слово']:
        reveal(name).click(force=True)
        expect(page.get_by_role('heading', name=name, exact=True)).to_be_visible()
        if name == 'Хрестики-нулики':
            page.get_by_role('button', name='Клітинка 1: порожня', exact=True).click(force=True)
            expect(page.locator('body')).to_contain_text('Хід: O')
        page.get_by_role('button', name=re.compile('^Назад')).dispatch_event('click')
        expect(page.get_by_role('tab', name='Ігри', exact=True)).to_be_visible()
        page.wait_for_timeout(350)

    def music():
        page.get_by_role('tab', name='Музика', exact=True).click(force=True)
        expect(page.get_by_role('button', name='Додати з файлів', exact=True)).to_be_enabled()
        page.wait_for_timeout(250)

    music()
    sample = root / 'AMID_browser_probe.wav'
    with wave.open(str(sample), 'wb') as sound:
        sound.setparams((1, 2, 8000, 0, 'NONE', 'not compressed'))
        sound.writeframes(b'\0\0' * 8000 * 6)
    with page.expect_file_chooser() as chooser:
        page.get_by_role('button', name='Додати з файлів', exact=True).click(force=True)
    chooser.value.set_files(str(sample))
    play = page.get_by_role('button', name='Грати AMID_browser_probe.wav', exact=True)
    expect(play).to_be_visible()
    play.click(force=True)
    wait_until(page, '() => window.__amidAudio.some(a => !a.paused && a.currentTime > 0.1)')
    page.get_by_role('button', name='Пауза', exact=True).click(force=True)
    wait_until(page, '() => window.__amidAudio.every(a => a.paused)')
    context.set_offline(True)
    page.reload(wait_until='domcontentloaded')
    semantics()
    leisure()
    music()
    expect(play).to_be_visible()
    play.click(force=True)
    wait_until(page, '() => window.__amidAudio.some(a => !a.paused && a.currentTime > 0.1)')
    if os.environ.get('AMID_BROWSER_EVIDENCE'):
        evidence = Path(os.environ['AMID_BROWSER_EVIDENCE'])
        evidence.mkdir(parents=True, exist_ok=True)
        page.screenshot(path=str(evidence / 'music-offline-phone.png'))
    page.get_by_role('button', name='Пауза', exact=True).click(force=True)
    context.set_offline(False)
    page.goto(url)
    expect(page.locator('#startup')).to_have_js_property('hidden', True)
    print('PASS actual Chromium: ten games, WAV import/playback and offline audio after reload', flush=True)


def check(build):
    with tempfile.TemporaryDirectory(prefix='amid-pwa-browser-') as directory:
        root = Path(directory)
        app = root / 'AMID-Offgrid'
        shutil.copytree(build, app)
        server = ThreadingHTTPServer(('127.0.0.1', 0), partial(QuietHandler, directory=str(root)))
        Thread(target=server.serve_forever, daemon=True).start()
        url = f'http://127.0.0.1:{server.server_port}/AMID-Offgrid/'
        try:
            with sync_playwright() as p:
                options = {'headless': True}
                if os.environ.get('AMID_TEST_CHROMIUM'):
                    options['executable_path'] = os.environ['AMID_TEST_CHROMIUM']
                browser = p.chromium.launch(**options)
                context = browser.new_context(service_workers='allow', viewport={'width': 390, 'height': 844})
                page = context.new_page()
                page.set_default_timeout(45000)
                errors = []
                page.on('pageerror', lambda error: (errors.append(str(error)), print('Browser error:', error, getattr(error, 'stack', ''), flush=True)))
                page.on('console', lambda message: print('Browser console:', message.text, flush=True) if message.type == 'error' else None)
                page.goto(url)
                expect(page.locator('#offline-status')).to_have_text('Офлайн: файли збережені', timeout=60000)
                expect(page.locator('#startup')).to_have_js_property('hidden', True)
                assert page.locator('#flutter-host flt-glass-pane').count() == 1
                bounds = page.locator('#flutter-host').bounding_box()
                assert bounds and bounds['y'] >= 44 and bounds['width'] == 390
                # Opaque synthetic marker, no personal data or existing profile.
                page.evaluate('localStorage.setItem("amid-web-integration", "preserve-me")')
                check_leisure(page, context, url, root)
                context.set_offline(True)
                page.reload(wait_until='domcontentloaded')
                expect(page.locator('#startup')).to_have_js_property('hidden', True)
                expect(page.locator('#offline-status')).to_have_text('Офлайн: файли збережені')
                page.goto(url + 'saved/deep/link', wait_until='domcontentloaded')
                expect(page.locator('#startup')).to_have_js_property('hidden', True)
                assert page.evaluate('localStorage.getItem("amid-web-integration")') == 'preserve-me'
                if os.environ.get('AMID_BROWSER_EVIDENCE'):
                    evidence = Path(os.environ['AMID_BROWSER_EVIDENCE'])
                    evidence.mkdir(parents=True, exist_ok=True)
                    page.screenshot(path=str(evidence / 'offline-phone.png'))
                print('PASS actual Chromium: first install, offline root/deep links, Flutter host layout', flush=True)
                context.set_offline(False)
                page.goto(url)
                expect(page.locator('#offline-status')).to_have_text('Офлайн: файли збережені')
                # Simulate one evicted static asset, not personal storage.
                removed = page.evaluate('''async () => {
                  const registration = await navigator.serviceWorker.getRegistration();
                  const key = (await caches.keys()).find(k => k.startsWith('amid-offgrid:' + registration.scope + ':'));
                  if (!key) throw new Error('Expected active app cache');
                  return await (await caches.open(key)).delete(new URL('assets/assets/starter.json', document.baseURI).href);
                }''')
                assert removed, 'Repair fixture must evict an actual bundled file'
                page.locator('#offline-status').click()
                page.locator('#prepare-offline').click()
                expect(page.locator('#offline-status')).to_have_text('Офлайн: файли збережені')
                wait_until(page, '''async () => {
                  const registration = await navigator.serviceWorker.getRegistration();
                  const key = (await caches.keys()).find(k => k.startsWith('amid-offgrid:' + registration.scope + ':'));
                  return !!await (await caches.open(key)).match(new URL('assets/assets/starter.json', document.baseURI).href);
                }''')
                print('PASS actual Chromium: missing static file repaired', flush=True)
                page.get_by_role('button', name='Закрити', exact=True).click()
                other = context.new_page()
                other.goto(url)
                expect(other.locator('#offline-status')).to_have_text('Офлайн: файли збережені')
                # Generate a real second build's worker in this disposable server only.
                css = app / 'pwa.css'
                css.write_text(css.read_text() + '\n/* integration update */\n')
                generate(app)
                page.locator('#offline-status').click()
                page.locator('#check-update').click()
                expect(page.locator('#update-app')).to_be_visible(timeout=60000)
                page.get_by_role('button', name='Закрити', exact=True).click()
                page.locator('#update-app').click()
                page.locator('#confirm-update').click()
                expect(page.locator('#action-detail')).to_contain_text('Спочатку закрий інші вкладки')
                other.close()
                with page.expect_navigation(wait_until='domcontentloaded'):
                    page.locator('#confirm-update').click()
                expect(page.locator('#startup')).to_have_js_property('hidden', True)
                expect(page.locator('#offline-status')).to_have_text('Офлайн: файли збережені')
                assert page.evaluate('localStorage.getItem("amid-web-integration")') == 'preserve-me'
                print('PASS actual Chromium: other window blocks activation; explicit update preserves data', flush=True)
                # A worker manifest whose served bytes change before install must fail closed.
                css.write_text(css.read_text() + '\n/* next release */\n')
                generate(app)
                css.write_text(css.read_text() + '\n/* unexpected bytes after manifest */\n')
                page.locator('#offline-status').click()
                page.locator('#check-update').click()
                expect(page.locator('#offline-status')).to_have_text('Офлайн: підготовка не вдалася', timeout=60000)
                context.set_offline(True)
                page.reload(wait_until='domcontentloaded')
                expect(page.locator('#startup')).to_have_js_property('hidden', True)
                assert page.evaluate('localStorage.getItem("amid-web-integration")') == 'preserve-me'
                assert not errors, errors
                print('PASS actual Chromium: corrupt replacement rejected; previous build still boots offline', flush=True)
                context.close()
                browser.close()
        finally:
            server.shutdown()
            server.server_close()


if __name__ == '__main__':
    check(Path(sys.argv[1] if len(sys.argv) > 1 else 'build/web').resolve())
