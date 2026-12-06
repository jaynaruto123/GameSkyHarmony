/**
 * WebView 统一工具
 *
 * 游民星空 H5 通过 UA 中是否含 "GSApp/" 判断是否为官方 APP 内嵌：
 *  - 非 APP 内嵌：工具页强制跳转 pcIndex.html（满屏下载 APP 提示、PC 排版不适配手机）
 *  - APP 内嵌：加载移动版，排版适配手机、无下载提示
 * 因此这里统一设置含 GSApp/ 的 UA，并给 URL 补 InGSApp / gsAppColorMode 参数，
 * 让鸿蒙 WebView 被识别为官方 APP 内嵌，从而得到正确的移动端排版。
 */
import webview from '@ohos.web.webview';

export class WebUtil {
  /** 模拟游民星空官方 APP 的 UA（关键：包含 GSApp/ 与 Mobile） */
  static readonly GAMERSKY_UA: string =
    'Mozilla/5.0 (Linux; Android 13; HarmonyOS) AppleWebKit/537.36 ' +
    '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36 GSApp/6.34.80 HarmonyOS';

  /**
   * 把游民 PC 版文章地址解析为官方 H5 正文页。
   * 接口返回的 contentUrl（www.gamersky.com/handbook/<月>/xxx.shtml）在 PC 站已 404，
   * 官方 APP 实际展示的是 m.gamersky.com 的 H5 正文页（按 contentId 渲染，
   * 数据来自 router.gamersky.com/@/postPage/index 接口，实测可用）。
   * 攻略集列表页（app.gamersky.com/autoinc/ku/...）与 H5 页本身不做转换。
   */
  static resolveArticleUrl(url: string): string {
    if (!url) {
      return url;
    }
    // H5 正文页与攻略集列表页保持原样
    if (url.includes('m.gamersky.com') || url.includes('app.gamersky.com')) {
      return url;
    }
    if (!url.includes('gamersky.com') || !url.includes('.shtml')) {
      return url;
    }
    const match: RegExpMatchArray | null = url.match(/(\d+)\.shtml/);
    if (match) {
      // 注意：不能带 appshare=true，否则 H5 进入"站外分享"模式，
      // 会在正文里显示"打开游民APP"提示条；APP 内嵌应走普通正文模式。
      return 'https://m.gamersky.com/handbook/index.html?contentId=' + match[1] +
        '&contentType=tieZi/gongLue';
    }
    return url;
  }

  /**
   * 给 URL 补上 APP 内嵌标识与深浅色参数。
   * 已有 query 用 & 追加，否则用 ? 追加。
   */
  static decorateUrl(url: string, isDark: boolean): string {
    if (!url) {
      return url;
    }
    const sep: string = url.includes('?') ? '&' : '?';
    return url + sep + 'InGSApp=1&gsAppColorMode=' + (isDark ? 'dark' : 'light');
  }

  /**
   * 仅对游民星空域名补 APP 内嵌参数；第三方（B站/优酷）保持原样，避免影响其播放器。
   */
  static decorateIfGamersky(url: string, isDark: boolean): string {
    if (!url) {
      return url;
    }
    return url.includes('gamersky.com') ? WebUtil.decorateUrl(url, isDark) : url;
  }

  /** 创建并配置好 UA 的 WebviewController */
  static createController(): webview.WebviewController {
    const controller: webview.WebviewController = new webview.WebviewController();
    try {
      controller.setCustomUserAgent(WebUtil.GAMERSKY_UA);
    } catch (err) {
      // 部分早期版本可能不支持，忽略
    }
    return controller;
  }

  /** 配置控制器 UA（供已在 build 中创建的 controller 调用） */
  static applyUserAgent(controller: webview.WebviewController): void {
    try {
      controller.setCustomUserAgent(WebUtil.GAMERSKY_UA);
    } catch (err) {
      // 忽略
    }
  }
}
