const REPLACEMENTS: Array<[RegExp, string]> = [
  [/Your browser does not support the canvas tag\./g, "您的浏览器不支持 Canvas，无法加载游戏。"],
  [/Your browser does not support JavaScript\./g, "您的浏览器未启用 JavaScript，无法加载游戏。"],
  [/An unknown error occurred\./g, "发生未知错误，请刷新页面重试。"],
  [
    /Error\\nThe following features required to run Godot projects on the Web are missing:/g,
    "错误\\n当前浏览器缺少运行本游戏（网页版）所需的功能：",
  ],
  // 引擎动态抛出的英文报错保留原文以便排查，但补上中文引导前缀。
  [/setStatusNotice\(err\.message\);/g, "setStatusNotice('加载失败：\\n' + err.message);"],
  [/setStatusNotice\(err\);/g, "setStatusNotice('加载失败：\\n' + err);"],
];

/**
 * Godot 导出的 HTML 壳自带一批写死的英文回退/报错文案（canvas/JS 不支持提示、
 * 未知错误、缺少浏览器特性清单）。网页首页面向中文访客，把这些固定文案本地化为
 * 中文；替换是幂等的，导出增强重复执行也不会叠加前缀。
 */
export function localizeShellText(html: string): string {
  let localized = html;
  for (const [pattern, replacement] of REPLACEMENTS) {
    localized = localized.replace(pattern, replacement);
  }
  return localized;
}
