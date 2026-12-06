/**
 * 正文 HTML 构建器
 * 把 postPage/index 返回的 contentInHtml 包装成完整自包含的 HTML 文档，
 * 用 WebView.loadData 本地渲染，彻底绕开远程 H5 页的 UA 判断 / XHR /
 * 注入脚本时序 / 二次重载这些不可控环节，根治"正文先显示后空白"。
 */
export class ArticleHtmlBuilder {
  /**
   * 接口返回的正文里 <img> 用 data-src 懒加载且默认 opacity:0，
   * 这里转成真实 src 并显示，避免正文图片一片空白。
   */
  private static normalizeImages(html: string): string {
    let out: string = html;
    // data-src -> src
    out = out.replace(/data-src=/g, 'src=');
    // 去掉隐藏图片的 opacity:0（保留其它样式）
    out = out.replace(/style="opacity:\s*0;?"/g, '');
    // 去掉空 href 属性
    out = out.replace(/\shref(\s|=|>)/g, '$1');
    // 图片按容器宽度自适应
    out = out.replace(/<img/g, '<img style="max-width:100%;height:auto;display:block;margin:10px auto;"');
    return out;
  }

  /**
   * 生成完整 HTML。
   * @param bodyHtml 正文 HTML（contentInHtml）
   * @param isDark 是否深色模式
   */
  static build(bodyHtml: string, isDark: boolean): string {
    const body: string = ArticleHtmlBuilder.normalizeImages(bodyHtml);
    const bg: string = isDark ? '#191919' : '#ffffff';
    const fg: string = isDark ? '#e0e0e0' : '#222222';
    const sub: string = isDark ? '#9a9a9a' : '#888888';
    const link: string = isDark ? '#7aa7ff' : '#3a6ea5';
    const css: string =
      '*{box-sizing:border-box;}' +
      'html,body{margin:0;padding:0;background:' + bg + ';color:' + fg + ';' +
      'font-size:16px;line-height:1.75;-webkit-text-size-adjust:100%;}' +
      'body{padding:14px 16px 32px;font-family:-webkit-system-font,system-ui,sans-serif;}' +
      'p{margin:10px 0;}' +
      'a{color:' + link + ';text-decoration:none;}' +
      'img{max-width:100%!important;height:auto!important;border-radius:4px;}' +
      '.ImageBox,.ImageFrame{width:100%!important;height:auto!important;}' +
      '.tc{text-align:center;color:' + fg + ';}' +
      'strong{font-weight:700;}' +
      '.referencecontent,.GsAppCompontTopAppDownLoad,.TopAppDownLoadFixed,' +
      '.Recommend-openApp,.downLoadMain,.guideDownLoad{display:none!important;}';
    // 用 data URL 之外的 loadData 方式：ArkTS Web.loadData(data, mimeType, encoding, baseUrl)
    return '<!DOCTYPE html><html><head><meta charset="UTF-8">' +
      '<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no">' +
      '<style>' + css + '</style></head><body>' + body + '</body></html>';
  }
}
