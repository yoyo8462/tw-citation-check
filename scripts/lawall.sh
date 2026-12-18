#!/bin/bash
# usage: lawall.sh PCODE 條號 [條號...]   例：lawall.sh G0340072 17-1 30
#        lawall.sh --refresh PCODE 條號   （不管快取多新都重抓）
# 從全國法規資料庫 LawAll 抓整部法規快取到本機（預設 ~/.cache/tw-lawall，可用 LAWALL_CACHE 改），印出指定條文全文（不截斷）
# 快取超過 LAWALL_MAX_AGE 天（預設 7 天）自動重抓；輸出會印快取下載時間
D="${LAWALL_CACHE:-$HOME/.cache/tw-lawall}"; mkdir -p "$D"
REFRESH=0; if [ "$1" = "--refresh" ]; then REFRESH=1; shift; fi
P=$1; shift
AGE="${LAWALL_MAX_AGE:-7}"
if [ -s "$D/$P.html" ] && [ -n "$(find "$D/$P.html" -mtime +"$AGE" 2>/dev/null)" ]; then REFRESH=1; fi
if [ $REFRESH = 1 ] || [ ! -s "$D/$P.html" ]; then
  curl -sL "https://law.moj.gov.tw/LawClass/LawAll.aspx?pcode=$P" -o "$D/$P.tmp"
  # 伺服器偶爾回錯誤頁（Unreachable Server）：沒有「法規名稱」就不寫進快取，請稍後重試
  if grep -q "法規名稱" "$D/$P.tmp"; then mv "$D/$P.tmp" "$D/$P.html"; else echo "下載失敗（全國法規資料庫回錯誤頁），請稍後重試：$P" >&2; exit 1; fi
fi
python3 - "$D/$P.html" "$@" <<'PY'
import re,html,sys,os,time
s=open(sys.argv[1],encoding='utf-8').read()
t=re.sub(r'<[^>]+>','\n',s); t=html.unescape(t); t=re.sub(r'\n\s*\n+','\n',t)
name=re.search(r'法規名稱：\s*\n?([^\n]+)',t); print('法規：',name.group(1).strip() if name else '?')
m=re.search(r'修正日期：\s*\n?([^\n]+)',t); print('修正日期：',m.group(1).strip() if m else '?')
print('快取下載時間：',time.strftime('%Y-%m-%d %H:%M',time.localtime(os.path.getmtime(sys.argv[1]))))
arts=re.split(r'\n(?=第 [\d\-]+ 條\n)',t)
idx={}
for a in arts:
    h=re.match(r'第 ([\d\-]+) 條\n',a)
    if h: idx[h.group(1)]=a
for n in sys.argv[2:]:
    a=idx.get(n)
    if not a: print(f'--- 第 {n} 條：查無 ---'); continue
    a=re.split(r'\n\s*第 [一二三四五六七八九十]+ [章節]',a)[0]
    print('---'); print(a.strip())
print('網址：https://law.moj.gov.tw/LawClass/LawAll.aspx?pcode='+sys.argv[1].split('/')[-1][:8])
PY
