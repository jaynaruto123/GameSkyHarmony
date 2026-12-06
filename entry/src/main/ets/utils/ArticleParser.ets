/**
 * 正文 HTML 解析器
 * 把 postPage/index 返回的 contentInHtml 解析成结构化块（文字/标题/图片/链接），
 * 由页面用原生 Text/Image 组件渲染，彻底绕开 WebView 的重载/空白问题。
 *
 * 正文标签结构简单：p（段落）、font>strong（小标题）、a（链接）、
 * div.ImageBox>img（图片，imageurl 为绝对地址）。
 */
import { ContentBlock, ContentBlockType } from '../model/Models';

export class ArticleParser {

  /** 去掉 HTML 标签并反转义常见实体，保留文本 */
  private static stripTags(html: string): string {
    let s: string = html.replace(/<[^>]*>/g, '');
    s = s.replace(/&nbsp;/g, ' ').replace(/&amp;/g, '&')
      .replace(/&lt;/g, '<').replace(/&gt;/g, '>')
      .replace(/&quot;/g, '"').replace(/&#39;/g, "'")
      .replace(/&ldquo;/g, '“').replace(/&rdquo;/g, '”');
    // 全角空格 U+3000 保留（正文缩进用），去掉首尾空白
    return s.trim();
  }

  /** 从 <img ...> 标签里取 imageurl（大图），没有则取 data-src / src */
  private static extractImgUrl(tag: string): string {
    const patterns: string[] = ['imageurl', 'data-src', 'src'];
    for (const attr of patterns) {
      const re = new RegExp(attr + '="([^"]+)"');
      const m: RegExpMatchArray | null = tag.match(re);
      if (m && m.length > 1) {
        let url: string = m[1];
        if (url.startsWith('//')) {
          url = 'https:' + url;
        }
        return url;
      }
    }
    return '';
  }

  /**
   * 解析正文 HTML 为块列表。
   * 按出现顺序扫描：优先匹配整段 <p>...</p>，其中若含 <img> 则单独出图片块，
   * 若含 <font class="tc"><strong>标题</strong></font> 则作小标题。
   */
  static parse(html: string): ContentBlock[] {
    const blocks: ContentBlock[] = [];
    if (!html) {
      return blocks;
    }
    // 统一换行，便于正则跨行匹配
    const src: string = html.replace(/\r\n/g, '\n');

    // 顺序扫描：匹配 <p ...>...</p> 或独立的 <img ...>（ImageBox 内）
    const segmentRe: RegExp = /<p\b[^>]*>([\s\S]*?)<\/p>|<img\b[^>]*>/gi;
    let match: RegExpExecArray | null;
    while ((match = segmentRe.exec(src)) !== null) {
      const whole: string = match[0];
      // 图片标签（ImageBox 内的 <img> 会被这个分支捕获，因为它在 <p> 之外）
      if (/^<img\b/i.test(whole)) {
        const url: string = ArticleParser.extractImgUrl(whole);
        if (url) {
          blocks.push({ type: 'image' as ContentBlockType, text: '', url: url, href: '' });
        }
        continue;
      }
      const inner: string = match[1] || '';
      // 段落里可能夹带图片（少数情况）：先切出图片
      const imgInP: RegExpMatchArray | null = inner.match(/<img\b[^>]*>/i);
      // 提取其中所有 <a href> 链接文本，做简单处理：整段作为文本，链接另起块
      const links: RegExpMatchArray | null = inner.match(/<a\b[^>]*href="([^"]+)"[^>]*>([\s\S]*?)<\/a>/i);

      // 小标题：<font class="tc"><strong>xxx</strong></font> 或 <strong>xxx</strong> 独占
      if (/<strong>[\s\S]*?<\/strong>/.test(inner) && ArticleParser.stripTags(inner).length <= 40 &&
          !links) {
        const text: string = ArticleParser.stripTags(inner);
        if (text) {
          blocks.push({ type: 'heading' as ContentBlockType, text: text, url: '', href: '' });
        }
        continue;
      }

      if (imgInP) {
        // 段落以图片为主：取图片
        const url: string = ArticleParser.extractImgUrl(imgInP[0]);
        if (url) {
          blocks.push({ type: 'image' as ContentBlockType, text: '', url: url, href: '' });
        }
        // 段落里图片外的文字
        const rest: string = ArticleParser.stripTags(inner.replace(/<img\b[^>]*>/gi, ''));
        if (rest) {
          blocks.push({ type: 'text' as ContentBlockType, text: rest, url: '', href: '' });
        }
        continue;
      }

      if (links && links.length >= 3) {
        // 含链接：链接文本作为 link 块（可点击），其余文本作为普通块
        const linkText: string = ArticleParser.stripTags(links[2]);
        blocks.push({ type: 'link' as ContentBlockType, text: linkText, url: '', href: links[1] });
        const rest: string = ArticleParser.stripTags(inner.replace(/<a\b[^>]*>[\s\S]*?<\/a>/gi, ''));
        if (rest) {
          blocks.push({ type: 'text' as ContentBlockType, text: rest, url: '', href: '' });
        }
        continue;
      }

      const text: string = ArticleParser.stripTags(inner);
      if (text) {
        blocks.push({ type: 'text' as ContentBlockType, text: text, url: '', href: '' });
      }
    }

    // 兜底：若一个块都没解析到（结构异常），把纯文本整体作为单块
    if (blocks.length === 0) {
      const text: string = ArticleParser.stripTags(html);
      if (text) {
        blocks.push({ type: 'text' as ContentBlockType, text: text, url: '', href: '' });
      }
    }
    return blocks;
  }
}
