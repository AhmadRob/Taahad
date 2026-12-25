from playwright.sync_api import sync_playwright
S={'academy':'https://rasheed-ai-academy.onrender.com/','access':'https://rasheed-ai-access-control.onrender.com/'}
with sync_playwright() as p:
    b=p.chromium.launch()
    for n,u in S.items():
        g=b.new_page(viewport={'width':1440,'height':900},device_scale_factor=2)
        for k in range(4):
            try: g.goto(u,timeout=120000); g.wait_for_timeout(20000); break
            except Exception as e: print(n,e)
        print(g.evaluate('getComputedStyle(document.querySelector("h1")||document.body).fontFamily'))
        print(n,g.url,g.title(),g.inner_text('body')[:600]); print([(a.inner_text()[:40],a.get_attribute('href')) for a in g.locator('a,button').all()[:40]])
        g.screenshot(path=f'out/{n}.png'); g.screenshot(path=f'out/{n}-full.png',full_page=True)
