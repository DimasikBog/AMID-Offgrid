# Встановлення AMID Offgrid — пріоритет iPhone та Windows

Основні тестові пристрої: iPhone та ноутбук ASUS TUF Gaming F15 (Windows). Android збірка залишається додатковою, оскільки Android-пристрою для тестування немає.

## iPhone — нативне встановлення

Ціль: підписаний застосунок через TestFlight або App Store. Вебверсія Safari/PWA — лише тимчасова/додаткова можливість, не заміна native app. CI unsigned app не встановлюється на звичайний iPhone без підпису та provisioning. Потрібна Apple-підтримувана процедура підписування.

## Windows — ASUS TUF Gaming F15

Ціль: нормальний інсталятор (MSIX або installer), встановлення в Windows, ярлик Start menu, оновлення та видалення через Settings → Apps. До появи інсталятора CI bundle не слід називати installer: потрібно завантажити всі файли Release folder і запускати exe з правильною структурою.

## Web

[Вебверсія](https://dimasikbog.github.io/AMID-Offgrid/) залишається резервною опцією, але не основним способом інсталяції.

## Android

Додатковий target: APK/AAB; без фізичного Android-пристрою перевірка інсталяції не підтверджена.

[Релізи](https://github.com/DimasikBog/AMID-Offgrid/releases) · [Native installation plan](NATIVE_INSTALL.md)
