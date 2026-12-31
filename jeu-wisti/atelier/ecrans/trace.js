// Trace chaque SVG avec Chromium, sur fond transparent.
const fs = require("fs"), { chromium } = require("playwright");
(async () => {
	const q = JSON.parse(fs.readFileSync(process.argv[2])), nav = await chromium.launch(), page = await nav.newPage({ viewport: { width: 1800, height: 1400 } });
	const police = (n, f, p) => `@font-face{font-family:"${n}";font-weight:${p};src:url(data:font/woff;base64,${fs.readFileSync(f).toString("base64")})}`;
	await page.setContent(`<style>${police("Cabin", q.cabin, 700)}${police("Rond", q.rond, 800)}body{margin:0;background:transparent}svg{display:block}</style><p style="font:700 9px Cabin">a</p><p style="font:800 9px Rond">a</p><div id=z></div>`);
	await page.evaluate(() => document.fonts.ready);
	for (const { n, s } of q.L) {
		await page.evaluate((s) => { document.getElementById("z").innerHTML = s; }, s);
		await page.locator("#z > svg").screenshot({ path: `${q.d}/${n}.png`, omitBackground: true });
	}
	await nav.close();
})();
