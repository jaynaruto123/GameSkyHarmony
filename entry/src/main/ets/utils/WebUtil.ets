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
    // 新版图文攻略 roadbooks：直接转官方 APP 端地址并带小程序模式参数，
    // 保证在 WebView 内以移动端排版渲染（否则 www 站会跳 PC 版，横向溢出、排版错乱）
    if (url.includes('gamersky.com/tools/guide-map/roadbooks/')) {
      const fixed: string = url.replace('www.gamersky.com', 'app.gamersky.com');
      const sep: string = fixed.includes('?') ? '&' : '?';
      return fixed + sep + 'gsAppMinProgram=true&gsAppOpenWithSelf=true&appNavigationBarStyle=kNoneBar';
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
   * 判断页面内导航的 URL 是否需要拦截重写。
   * 正文页里的"点击此处查看/相关内容"推荐文章是游民 PC 站 .shtml 地址（已 404），
   * 必须拦截并转成官方 H5 正文页，否则点开是空白/404。
   * 返回空字符串表示无需拦截。
   */
  static interceptNavigation(url: string, isDark: boolean): string {
    if (!url) {
      return '';
    }
    // 接口请求（含 /@/ 路径或 ContentUrl= 参数）绝不拦截。
    // 正文页会发 XHR：router.gamersky.com/@/lists/getListElements?...ContentUrl=...xxx.shtml，
    // 其 URL 同时含 gamersky.com 与 .shtml，早期版本误判为文章链接并 loadUrl，
    // 导致整页被导航走 —— 表现为"正文一闪就变空白"。
    if (url.includes('/@/') || url.includes('ContentUrl=') || url.includes('Contenturl=')) {
      return '';
    }
    // 已是官方 H5 / 第三方链接，不拦截
    if (url.includes('m.gamersky.com') || url.includes('app.gamersky.com')) {
      return '';
    }
    // 新版图文攻略 roadbooks -> 统一走 resolveArticleUrl（官方 APP 端 + 小程序参数）
    if (url.includes('gamersky.com/tools/guide-map/roadbooks/')) {
      return WebUtil.decorateUrl(WebUtil.resolveArticleUrl(url), isDark);
    }
    // 游民 PC 站文章 .shtml -> H5 正文页。
    // 必须精确匹配"路径以 .shtml 结尾"（可带 query），避免误伤把 .shtml 放在
    // 查询参数里的接口 URL。
    if (/^https?:\/\/[^\/]*gamersky\.com\/[^\?#]*\.shtml(\?|$)/i.test(url)) {
      const resolved: string = WebUtil.resolveArticleUrl(url);
      return WebUtil.decorateUrl(resolved, isDark);
    }
    return '';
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

  /**
   * 页面加载完成后注入的清理脚本。
   * 游民 H5 里这些"下载APP/在App中打开"元素用 CSS 类名固定，直接隐藏：
   *  - .GsAppOpenButton / .GsAppOpenButton_fz  顶部"在App中打开"浮标
   *  - .GsAppCompontTopAppDownLoad / .TopAppDownLoadFixed 顶部下载横幅
   *  - .Recommend-openApp 正文推荐里的"打开游民APP"
   *  - .guideDownLoad / .downLoadMain 地图页整屏下载弹窗
   *  - #gsAreaContextOpen 展开全文的蒙层（正文已由展开脚本处理）
   */
  static readonly CLEAN_JS: string =
    'var s=document.createElement("style");' +
    's.textContent=".GsAppOpenButton,.GsAppOpenButton_fz,.GsAppCompontTopAppDownLoad,' +
    '.TopAppDownLoadFixed,.Recommend-openApp,.guideDownLoad,.downLoadMain,' +
    '.downLoadMain-btn,.pcCodeMain,#gsAreaContextOpen{display:none!important;}";' +
    'document.head.appendChild(s);';

  /**
   * 正文页脚本：自动展开被折叠的长正文（H5 默认截断到固定高度，需点"展开全文"）。
   * 用轮询等待正文渲染完成后设置 height:auto，并隐藏展开蒙层。
   */
  static readonly EXPAND_JS: string =
    'var n=0;var t=setInterval(function(){' +
    'var b=document.getElementById("gsAreaContextOpen");' +
    'if(b){b.click();}' +
    'var d=document.querySelector(".GsAppCompont_Detail");' +
    'if(d&&d.firstChild){d.style.height="auto";' +
    'var m=document.querySelector(".gsAreaContextOpen");if(m)m.style.display="none";' +
    'clearInterval(t);}' +
    'if(++n>40)clearInterval(t);},300);';

  /**
   * 地图页延时清理：下载弹窗是交互触发、DOM 动态插入的，需要多次扫描隐藏。
   */
  static readonly MAP_CLEAN_JS: string =
    'var k=0;var m=setInterval(function(){' +
    'var a=document.querySelectorAll(".downLoadMain,.downLoadMain-btn,.pcCodeMain,' +
    '.guideDownLoad,.GsAppOpenButton,.GsAppOpenButton_fz");' +
    'for(var i=0;i<a.length;i++){a[i].style.setProperty("display","none","important");}' +
    'if(++k>30)clearInterval(m);},300);';

  /**
   * 正文页链接改写脚本：把页面内指向游民 PC 站 .shtml 的文章链接，
   * 原地改写成官方 H5 正文页地址（contentId），这样点击推荐文章可直接打开，
   * 无需依赖原生 onLoadIntercept 拦截（实测该回调会误伤正文页的 XHR 导致整页空白）。
   * 用定时扫描覆盖 H5 异步渲染出来的"相关内容"链接。
   */
  static readonly LINK_REWRITE_JS: string =
    'var L=function(){var a=document.querySelectorAll("a[href*=\\".shtml\\"]");' +
    'for(var i=0;i<a.length;i++){var h=a[i].getAttribute("href")||"";' +
    'if(h.indexOf("m.gamersky.com")>=0||h.indexOf("app.gamersky.com")>=0)continue;' +
    'var m=h.match(/(\\d+)\\.shtml/);' +
    'if(m){a[i].setAttribute("href","https://m.gamersky.com/handbook/index.html?contentId="+' +
    'm[1]+"&contentType=tieZi/gongLue&InGSApp=1&gsAppColorMode=light");}}};' +
    'L();var lr=setInterval(L,1000);setTimeout(function(){clearInterval(lr);},30000);';

  /** 对控制器执行注入脚本（忽略执行失败） */
  static inject(controller: webview.WebviewController, script: string): void {
    try {
      controller.runJavaScript(script);
    } catch (err) {
      // 页面尚未就绪等场景忽略
    }
  }
}
