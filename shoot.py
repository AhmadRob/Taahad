from playwright.sync_api import sync_playwright
with sync_playwright() as p:
    b=p.chromium.launch(args=['--use-gl=swiftshader','--enable-unsafe-swiftshader']); g=b.new_page(viewport={'width':390,'height':844},device_scale_factor=3)
    g.on('console',lambda m:print(m.text)); g.goto('http://localhost:8000/'); g.wait_for_timeout(15000); g.screenshot(path='out/home.png')
    for y in (350,366,382,398,335):
        g.mouse.click(352,y); g.wait_for_timeout(2500); n=f'out/after-{y}.png'; g.screenshot(path=n)
        if open(n,'rb').read()!=open('out/home.png','rb').read(): break
