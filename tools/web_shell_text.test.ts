import { describe, expect, test } from "bun:test";
import { localizeShellText } from "./web_shell_text";

const SHELL_SAMPLE = `<!DOCTYPE html>
<html lang="en">
\t<body>
\t\t<canvas id="canvas">
\t\t\tYour browser does not support the canvas tag.
\t\t</canvas>
\t\t<noscript>
\t\t\tYour browser does not support JavaScript.
\t\t</noscript>
\t\t<script>
function displayFailureNotice(err) {
\tconsole.error(err);
\tif (err instanceof Error) {
\t\tsetStatusNotice(err.message);
\t} else if (typeof err === 'string') {
\t\tsetStatusNotice(err);
\t} else {
\t\tsetStatusNotice('An unknown error occurred.');
\t}
}
const missingMsg = 'Error\\nThe following features required to run Godot projects on the Web are missing:\\n';
\t\t</script>
\t</body>
</html>`;

describe("Web shell i18n", () => {
	test("localizes the fixed English fallback and error texts", () => {
		const html = localizeShellText(SHELL_SAMPLE);
		expect(html).toContain("您的浏览器不支持 Canvas，无法加载游戏。");
		expect(html).toContain("您的浏览器未启用 JavaScript，无法加载游戏。");
		expect(html).toContain("发生未知错误，请刷新页面重试。");
		expect(html).toContain("当前浏览器缺少运行本游戏（网页版）所需的功能：");
		expect(html).not.toContain("Your browser does not support");
		expect(html).not.toContain("An unknown error occurred");
		expect(html).not.toContain("are missing");
	});

	test("prefixes dynamic engine errors with a Chinese hint", () => {
		const html = localizeShellText(SHELL_SAMPLE);
		expect(html).toContain("setStatusNotice('加载失败：\\n' + err.message);");
		expect(html).toContain("setStatusNotice('加载失败：\\n' + err);");
	});

	test("is idempotent when export enhancement runs twice", () => {
		const once = localizeShellText(SHELL_SAMPLE);
		const twice = localizeShellText(once);
		expect(twice).toBe(once);
	});
});
