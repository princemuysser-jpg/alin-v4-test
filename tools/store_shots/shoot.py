"""Takes store screenshots from the live Flutter web store at phone sizes.

Steps come from steps.json: [{"device": "ios"|"play", "name": str,
"actions": [["tap", fx, fy] | ["wheel", dy] | ["wait", ms] | ["goto", url]]}]
fx/fy are fractions of the screen width/height. Prints a small preview of
each shot to the log and saves full-size PNGs in out/.
"""
import asyncio, base64, io, json, os, sys
from playwright.async_api import async_playwright
from PIL import Image

URL = 'https://alinplatform.com/store/'
DEVICES = {
    'ios': {'width': 430, 'height': 932, 'scale': 3},   # 1290 x 2796
    'play': {'width': 360, 'height': 720, 'scale': 3},  # 1080 x 2160
}

def preview(path, tag):
    im = Image.open(path).convert('RGB')
    im.thumbnail((360, 780))
    buf = io.BytesIO(); im.save(buf, 'JPEG', quality=70)
    data = base64.b64encode(buf.getvalue()).decode()
    print(f'@@PREVIEW {tag} {len(data)}')
    for i in range(0, len(data), 8000):
        print('@@P ' + data[i:i+8000])
    print(f'@@END {tag}', flush=True)

def dump_full(path, tag):
    im = Image.open(path).convert('RGB')
    buf = io.BytesIO(); im.save(buf, 'JPEG', quality=93)
    data = base64.b64encode(buf.getvalue()).decode()
    print(f'@@FULL {tag} {len(data)}')
    for i in range(0, len(data), 8000):
        print('@@F ' + data[i:i+8000])
    print(f'@@FEND {tag}', flush=True)

async def run(plan, full):
    os.makedirs('out', exist_ok=True)
    async with async_playwright() as p:
        browser = await p.chromium.launch()
        for dev_name in sorted({s['device'] for s in plan}):
            d = DEVICES[dev_name]
            ctx = await browser.new_context(
                viewport={'width': d['width'], 'height': d['height']},
                device_scale_factor=d['scale'], is_mobile=True, has_touch=True,
                locale='ar-IQ', timezone_id='Asia/Baghdad',
                user_agent='Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1')
            page = await ctx.new_page()
            await page.goto(URL, wait_until='networkidle', timeout=90000)
            await page.wait_for_timeout(9000)
            for step in [s for s in plan if s['device'] == dev_name]:
                for a in step.get('actions', []):
                    if a[0] == 'tap':
                        await page.mouse.click(a[1] * d['width'], a[2] * d['height'])
                        await page.wait_for_timeout(1800)
                    elif a[0] == 'tapt':  # x fraction, y in px from the top
                        await page.mouse.click(a[1] * d['width'], a[2])
                        await page.wait_for_timeout(1800)
                    elif a[0] == 'tapb':  # x fraction, y in px from the bottom
                        await page.mouse.click(a[1] * d['width'], d['height'] - a[2])
                        await page.wait_for_timeout(1800)
                    elif a[0] == 'wheel':
                        await page.mouse.move(d['width'] / 2, d['height'] / 2)
                        await page.mouse.wheel(0, a[1])
                        await page.wait_for_timeout(1500)
                    elif a[0] == 'wait':
                        await page.wait_for_timeout(a[1])
                    elif a[0] == 'goto':
                        await page.goto(a[1] if len(a) > 1 else URL, wait_until='networkidle', timeout=90000)
                        await page.wait_for_timeout(9000)
                path = f"out/{dev_name}-{step['name']}.png"
                await page.screenshot(path=path)
                tag = f"{dev_name}-{step['name']}"
                if step.get('shot', True):
                    preview(path, tag)
                    if full:
                        dump_full(path, tag)
            await ctx.close()
        await browser.close()

if __name__ == '__main__':
    plan = json.load(open(sys.argv[1]))
    asyncio.run(run(plan, full=os.environ.get('FULL') == '1'))
