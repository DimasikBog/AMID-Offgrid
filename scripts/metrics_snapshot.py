#!/usr/bin/env python3
"""Weekly repository metrics. Traffic API requires an owner-authenticated token."""
import json, os, urllib.request, datetime, pathlib
repo="DimasikBog/AMID-Offgrid"
headers={"Accept":"application/vnd.github+json","User-Agent":"AMID-Offgrid-Metrics"}
token=os.getenv("GH_TRAFFIC_TOKEN")
if token: headers["Authorization"]="Bearer "+token
def get(path):
    req=urllib.request.Request("https://api.github.com/repos/"+repo+path,headers=headers)
    with urllib.request.urlopen(req,timeout=20) as res:return json.load(res)
out={"date":datetime.date.today().isoformat(),"repository":repo}
try:
    r=get("")
    out.update(stars=r.get("stargazers_count"),forks=r.get("forks_count"),open_issues=r.get("open_issues_count"))
    rel=get("/releases/latest")
    out["latest_release"]=rel.get("tag_name")
    out["release_asset_downloads"]=sum(a.get("download_count",0) for a in rel.get("assets",[]))
except Exception as e: out["public_api_error"]=str(e)
if token:
    for key,path in [("views","/traffic/views"),("clones","/traffic/clones")]:
        try:out[key]=get(path)
        except Exception as e:out[key+"_error"]=str(e)
else:out["traffic_note"]="GH_TRAFFIC_TOKEN secret not set; views/clones omitted"
folder=pathlib.Path("metrics");folder.mkdir(exist_ok=True)
(folder/(out["date"]+".json")).write_text(json.dumps(out,indent=2)+"\n",encoding="utf-8")
