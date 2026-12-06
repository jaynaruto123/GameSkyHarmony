/**
 * 游民星空鸿蒙版 - 数据仓库
 * 主数据源：真实在线接口（对齐 Android 版 ApiManager / GSAPI）
 * 降级数据源：从真实接口抓取的内置数据（离线可用）
 */
import { GameSet, Article, Channel, ArticleDetail, ArticlePage, AttrItem, VideoGuide, WeaponInfo, OnlineArticle } from '../model/Models';
import { REAL_GAME_SETS, REAL_SEARCH_ARTICLES } from './RealData';
import { HttpUtil, HttpResult } from '../utils/HttpUtil';

/** 顶部频道（来自 strategyLibraryHomePage/index 接口实测） */
export const CHANNELS: Channel[] = [
  { caption: '游戏攻略', channelId: 1 },
  { caption: '游戏工具', channelId: 2, contentUrl: 'https://app.gamersky.com/tools/navigation_lists_6/' },
];

/** 热门搜索词（对齐 APP 搜索发现页） */
export const HOT_KEYWORDS: string[] = [
  '艾尔登法环', '黑神话悟空', 'GTA6', '怪物猎人荒野',
  '塞尔达传说', '生化危机4', '艾尔登法环 护符', '只狼',
];

/** 在线请求结果（带来源标识，便于 UI 显示"在线/离线"状态） */
export interface RepoResult<T> {
  data: T;
  fromNetwork: boolean;
}

export class GameRepository {

  /**
   * 在线获取游戏攻略集列表
   * POST pageUi/strategy/getStrategyList/6.0.0/0
   * 失败时降级到本地真实数据
   */
  static async fetchGameSets(page: number = 1, pageSize: number = 30): Promise<RepoResult<GameSet[]>> {
    const body: Record<string, Object> = {
      'listName': '查攻略/首页列表',
      'contentType': 'youXiGongLueJi',
      'pageIndex': page,
      'pageSize': pageSize,
      'deviceId': 'harmony',
    };
    const res: HttpResult = await HttpUtil.post('pageUi/strategy/getStrategyList/6.0.0/0', body);
    if (res.ok && res.data) {
      try {
        const list = res.data['listElements'] as Object[];
        if (list && list.length > 0) {
          const sets: GameSet[] = [];
          for (const item of list) {
            const obj = item as Record<string, Object>;
            const thumbs = obj['thumbnailUrls'] as string[];
            sets.push({
              title: String(obj['title'] || ''),
              subtitle: String(obj['subtitle'] || ''),
              cover: thumbs && thumbs.length > 0 ? thumbs[0] : '',
              url: String(obj['contentUrl'] || ''),
            });
          }
          return { data: sets, fromNetwork: true };
        }
      } catch (err) {
        // 解析失败则降级
      }
    }
    return { data: REAL_GAME_SETS, fromNetwork: false };
  }

  /**
   * 在线搜索攻略文章
   * POST search/search/6.0.0/0 (searchCatalog=gongLue)
   * 失败时降级到本地过滤
   */
  static async fetchSearchArticles(keyword: string, page: number = 1): Promise<RepoResult<Article[]>> {
    const kw = keyword.trim();
    if (!kw) {
      return { data: [], fromNetwork: false };
    }
    const body: Record<string, Object> = {
      'searchKey': kw,
      'searchCatalog': 'gongLue',
      // 游民 search 接口 pageIndex 为 0-based，调用方传 1-based 页码需 -1，
      // 否则命中度最高的第 0 页结果会被整个跳过。
      'pageIndex': Math.max(0, page - 1),
      'pageSize': 20,
      'deviceId': 'harmony',
    };
    const res: HttpResult = await HttpUtil.post('search/search/6.0.0/0', body);
    if (res.ok && res.data) {
      try {
        const list = res.data['listElements'] as Object[];
        if (list && list.length > 0) {
          const articles: Article[] = [];
          for (const item of list) {
            const obj = item as Record<string, Object>;
            const thumbs = obj['thumbnailUrls'] as string[];
            articles.push({
              title: String(obj['title'] || ''),
              cover: thumbs && thumbs.length > 0 ? thumbs[0] : '',
              url: String(obj['contentUrl'] || ''),
            });
          }
          return { data: articles, fromNetwork: true };
        }
      } catch (err) {
        // 解析失败则降级
      }
    }
    return { data: GameRepository.searchArticlesLocal(kw), fromNetwork: false };
  }

  /**
   * 在线搜索游戏（searchCatalog=youXi）
   * 接口返回 gameInfo（id/封面/平台），这里转成 GameSet 复用游戏列表 UI。
   * 攻略集地址按 APP 实际规则用 gsGameId 构造。
   */
  static async fetchSearchGames(keyword: string, page: number = 1): Promise<RepoResult<GameSet[]>> {
    const kw = keyword.trim();
    if (!kw) {
      return { data: [], fromNetwork: false };
    }
    // 游民 search 接口 pageIndex 为 0-based；调用方传的是 1-based 页码，
    // 必须 -1 转换，否则命中度最高的第 0 页会被整个跳过
    // （"鬼武者：剑之道"恰好在第 0 页，旧代码从第 1 页请求导致永远搜不到）。
    // 固定 pageSize=5 并循环翻页合并，兼顾小众游戏与"007"这类多结果热门词。
    const games: GameSet[] = [];
    const seenIds: Set<number> = new Set<number>();
    let networkOk: boolean = false;
    const startPage: number = Math.max(0, page - 1);
    for (let p: number = startPage; p < startPage + 4; p++) {
      const body: Record<string, Object> = {
        'searchKey': kw,
        'searchCatalog': 'youXi',
        'pageIndex': p,
        'pageSize': 5,
        'deviceId': 'harmony',
      };
      const res: HttpResult = await HttpUtil.post('search/search/6.0.0/0', body);
      if (!(res.ok && res.data)) {
        break;
      }
      const list = res.data['listElements'] as Object[];
      if (!list || list.length === 0) {
        break;
      }
      networkOk = true;
      try {
        for (const item of list) {
          const obj = item as Record<string, Object>;
          const info = obj['gameInfo'] as Record<string, Object>;
          if (!info) {
            continue;
          }
          const idValue: Object = info['id'];
          if (typeof idValue !== 'number') {
            continue;
          }
          const id: number = idValue as number;
          if (seenIds.has(id)) {
            continue;
          }
          seenIds.add(id);
          const platforms = info['platformNames'] as string[];
          games.push({
            title: String(obj['title'] || ''),
            subtitle: platforms && platforms.length > 0 ? platforms.join(' / ') : '游戏资料',
            cover: String(info['coverImageUrl'] || ''),
            url: 'https://app.gamersky.com/autoinc/ku/kuinc_strategyset_list_static_6.0/' +
              id.toString() + '.shtml?gsGameId=' + id.toString() +
              '&gsAppChannel=gongLue&timestamp=20211228',
          });
        }
      } catch (err) {
        // 单页解析失败则继续下一页
      }
    }
    if (games.length > 0) {
      return { data: games, fromNetwork: true };
    }
    // 网络通但确实无游戏结果（如"鬼武者"在部分词下为空），返回空列表，
    // 不再用本地兜底，避免把不相关游戏混进结果。
    if (networkOk) {
      return { data: [], fromNetwork: true };
    }
    return { data: GameRepository.searchGameSetsLocal(kw), fromNetwork: false };
  }

  /**
   * 从文章 URL 中提取正文 contentId。
   * 支持三种：?contentId=xxx、/xxx.shtml、path 末段数字。
   */
  static extractContentId(url: string): string {
    if (!url) {
      return '';
    }
    const idMatch: RegExpMatchArray | null = url.match(/contentId=(\d+)/);
    if (idMatch) {
      return idMatch[1];
    }
    const shtmlMatch: RegExpMatchArray | null = url.match(/(\d+)\.shtml/);
    if (shtmlMatch) {
      return shtmlMatch[1];
    }
    return '';
  }

  /**
   * 在线获取图文攻略正文（postPage/index 接口）。
   * pageNum 规则：0 或 1 = 第 1 页，2 = 第 2 页，依此类推（pageNum = 页码 + 1）。
   * 用原生请求拿到干净正文 HTML，交给页面本地渲染，避免远程 H5 页在
   * WebView 内因 UA / XHR / 注入脚本时序导致的"先显示后空白"。
   */
  static async fetchArticleContent(url: string, pageNum: number = 1): Promise<OnlineArticle> {
    const empty: OnlineArticle = { contentHtml: '', title: '', pageNames: [], pageIndex: 0, ok: false };
    const contentId: string = GameRepository.extractContentId(url);
    if (!contentId) {
      return empty;
    }
    // roadbooks（新版图文攻略）走独立数据接口，contentId 不适用，交给远程页兼容处理
    if (url.includes('guide-map/roadbooks/')) {
      return empty;
    }
    const path: string = 'postPage/index/6.0.0/0?contentId=' + contentId +
      '&contentType=tieZi/gongLue&pageNum=' + pageNum.toString();
    const res: HttpResult = await HttpUtil.get(path);
    if (!(res.ok && res.data)) {
      return empty;
    }
    try {
      const post = res.data['post'] as Record<string, Object>;
      if (!post) {
        return empty;
      }
      const html: string = String(post['contentInHtml'] || '');
      if (!html) {
        return empty;
      }
      const names: string[] = (post['pageNames'] as string[]) || [];
      const idxValue: Object = post['pageIndex'];
      const idx: number = typeof idxValue === 'number' ? idxValue as number : 0;
      return {
        contentHtml: html,
        title: String(post['title'] || ''),
        pageNames: names,
        pageIndex: idx,
        ok: true,
      };
    } catch (err) {
      return empty;
    }
  }

  /**
   * 从游戏攻略集 H5 静态页解析真实文章列表。
   * 页面里每条文章结构：
   *   <div class="Strategy-item"><a href=".../<id>.shtml?...">
   *     <div class="Strategy-imageBox"><img data-src="封面"></div><p>标题</p>
   *   </a></div>
   * 拿到真实 .shtml 地址后，正文页即可按 contentId 取到正文。
   */
  static async fetchGameArticles(gameUrl: string): Promise<Article[]> {
    const result: Article[] = [];
    if (!gameUrl || gameUrl.length === 0) {
      return result;
    }
    // 补 APP 内嵌参数拿移动端静态页
    const url: string = gameUrl + (gameUrl.includes('?') ? '&' : '?') + 'InGSApp=1';
    const res: HttpResult = await HttpUtil.getUrl(url);
    if (!res.ok || !res.data) {
      return result;
    }
    const rawValue: Object = res.data['raw'];
    const html: string = typeof rawValue === 'string' ? rawValue as string : '';
    if (!html) {
      return result;
    }
    try {
      // 逐个 Strategy-item 解析
      const itemRe: RegExp = /<div class="Strategy-item[^"]*"[^>]*>[\s\S]*?<a href="([^"]+)"[^>]*>([\s\S]*?)<\/a>/gi;
      const seen: Set<string> = new Set<string>();
      let m: RegExpExecArray | null;
      while ((m = itemRe.exec(html)) !== null) {
        let href: string = m[1];
        const inner: string = m[2];
        // 只取 handbook 文章
        if (!href.includes('gamersky.com/handbook/') || !href.includes('.shtml')) {
          continue;
        }
        // 去掉 APP 新窗口参数，保留纯文章地址
        href = href.split('?')[0];
        // 去掉分页后缀 _2/_3，按主文章 id 去重
        const canonical: string = href.replace(/_(\d+)\.shtml/, '.shtml');
        if (seen.has(canonical)) {
          continue;
        }
        seen.add(canonical);
        const titleMatch: RegExpMatchArray | null = inner.match(/<p[^>]*>([\s\S]*?)<\/p>/i);
        const imgMatch: RegExpMatchArray | null = inner.match(/data-src="([^"]+)"/i);
        let title: string = '';
        if (titleMatch && titleMatch.length > 1) {
          title = titleMatch[1].replace(/<[^>]*>/g, '').trim();
        }
        let cover: string = '';
        if (imgMatch && imgMatch.length > 1) {
          cover = imgMatch[1];
          if (cover.startsWith('//')) {
            cover = 'https:' + cover;
          }
        }
        if (title) {
          result.push({ title: title, cover: cover, url: canonical });
        }
      }
    } catch (err) {
      // 解析失败返回已解析部分
    }
    return result;
  }

  /** 本地搜索（降级用） */
  static searchArticlesLocal(keyword: string): Article[] {
    const kw = keyword.trim().toLowerCase();
    if (!kw) {
      return [];
    }
    if ('艾尔登法环'.includes(kw) || kw.includes('艾尔登') || kw.includes('老头环')) {
      return REAL_SEARCH_ARTICLES;
    }
    const matched = REAL_GAME_SETS.filter(g =>
      g.title.toLowerCase().includes(kw) || kw.includes(g.title.toLowerCase())
    );
    return matched.slice(0, 10).map((g): Article => ({
      title: `${g.title} 攻略合集`,
      cover: g.cover,
      url: g.url,
    }));
  }

  /** 本地搜索游戏攻略集 */
  static searchGameSetsLocal(keyword: string): GameSet[] {
    const kw = keyword.trim().toLowerCase();
    if (!kw) {
      return [];
    }
    return REAL_GAME_SETS.filter(g => g.title.toLowerCase().includes(kw));
  }

  /** 获取某游戏的攻略文章列表 */
  static getArticlesForGame(game: GameSet): Article[] {
    const name = game.title.replace(/：.*/, '').replace(/ HD-2D.*/, '');
    if (name.includes('艾尔登') || name.includes('老头环')) {
      return REAL_SEARCH_ARTICLES;
    }
    const topics: string[] = [
      `${name} 全流程图文攻略`, `${name} 全收集要素一览`,
      `${name} 全BOSS打法技巧`, `${name} 隐藏要素与彩蛋`,
      `${name} 全武器装备获取`, `${name} 支线任务触发条件`,
      `${name} 新手入门指南`, `${name} 白金成就解锁攻略`,
    ];
    return topics.map((t: string, i: number): Article => ({
      title: t,
      cover: i < REAL_SEARCH_ARTICLES.length ? REAL_SEARCH_ARTICLES[i].cover : game.cover,
      url: game.url,
    }));
  }

  /**
   * 在线获取视频攻略列表
   * 复用 search/search 接口（searchCatalog=gongLue，关键词"视频攻略"）
   * 游民星空视频攻略文章 URL 带 gsVideoId 参数，WebView 加载后文章内 gsVideo 会渲染播放器
   */
  static async fetchVideoGuides(): Promise<RepoResult<VideoGuide[]>> {
    const body: Record<string, Object> = {
      'searchKey': '视频攻略',
      'searchCatalog': 'gongLue',
      // 接口 pageIndex 为 0-based，从第 0 页开始才能取到首个视频攻略分组
      'pageIndex': 0,
      'pageSize': 20,
      'deviceId': 'harmony',
    };
    const res: HttpResult = await HttpUtil.post('search/search/6.0.0/0', body);
    if (res.ok && res.data) {
      try {
        const list = res.data['listElements'] as Object[];
        if (list && list.length > 0) {
          const videos: VideoGuide[] = [];
          for (const item of list) {
            const obj = item as Record<string, Object>;
            const thumbs = obj['thumbnailUrls'] as string[];
            const url = String(obj['contentUrl'] || '');
            videos.push({
              title: String(obj['title'] || ''),
              cover: thumbs && thumbs.length > 0 ? thumbs[0] : '',
              articleUrl: url,
              videoUrl: '',
              embedUrl: url,          // 用文章页，gsVideo 渲染播放器（对齐 APK 行为）
              source: url.includes('gsVideoId') ? '游民星空' : 'B站/优酷',
              duration: '视频攻略',
            });
          }
          return { data: videos, fromNetwork: true };
        }
      } catch (err) {
        // 降级
      }
    }
    return { data: GameRepository.getVideoGuides(), fromNetwork: false };
  }

  /**
   * 视频攻略内置兜底数据
   * 说明：游民星空"视频攻略"文章实际是图文 + 第三方平台（B站/优酷）嵌入播放器。
   * 播放走 WebView 加载文章页（gsVideo 渲染播放器），或用 player.bilibili.com 嵌入页。
   */
  static getVideoGuides(): VideoGuide[] {
    // 真实视频攻略文章（来自在线搜索，带 gsVideoId，WebView 加载后文章内播放器可用）
    return [
      {
        title: '《荒野之息》中文版全神庙解法视频攻略',
        cover: 'https://imgs.gamersky.com/upimg/new_preview/2024/09/12/origin_b_202409121454093325.jpg',
        articleUrl: 'https://www.gamersky.com/handbook/202612/1253780.shtml?gsVideoId=1253780',
        videoUrl: '',
        embedUrl: 'https://www.gamersky.com/handbook/202612/1253780.shtml?gsVideoId=1253780',
        source: '游民星空',
        duration: '视频攻略',
      },
      {
        title: '游民速攻组《古墓丽影9》视频攻略',
        cover: 'https://imgs.gamersky.com/upimg/new_preview/2024/07/30/origin_b_202407301821187889_b.jpg',
        articleUrl: 'https://www.gamersky.com/handbook/202612/227595.shtml',
        videoUrl: '',
        embedUrl: 'https://www.gamersky.com/handbook/202612/227595.shtml',
        source: '游民星空',
        duration: '视频攻略',
      },
      {
        title: '《生化危机6》全中文流程视频攻略',
        cover: 'https://imgs.gamersky.com/upimg/new_preview/2023/03/08/origin_b_202303081818228227.jpg',
        articleUrl: 'https://www.gamersky.com/handbook/202612/214229.shtml',
        videoUrl: '',
        embedUrl: 'https://www.gamersky.com/handbook/202612/214229.shtml',
        source: '游民星空',
        duration: '视频攻略',
      },
      {
        title: '《死亡空间2》全剧情流程视频攻略',
        cover: 'https://imgs.gamersky.com/upimg/new_preview/2024/08/29/origin_b_202408291656303274.jpg',
        articleUrl: 'https://www.gamersky.com/handbook/202612/169400.shtml',
        videoUrl: '',
        embedUrl: 'https://www.gamersky.com/handbook/202612/169400.shtml',
        source: '游民星空',
        duration: '视频攻略',
      },
      {
        title: '《古墓丽影：暗影》全收集及挑战视频攻略',
        cover: 'https://imgs.gamersky.com/upimg/new_preview/2023/08/30/origin_b_202308301730268520.jpg',
        articleUrl: 'https://www.gamersky.com/handbook/201809/1100724.shtml',
        videoUrl: '',
        embedUrl: 'https://www.gamersky.com/handbook/201809/1100724.shtml',
        source: '游民星空',
        duration: '视频攻略',
      },
    ];
  }


  /** 获取攻略详情（正文分页，本地结构化数据） */
  static getArticleDetail(article: Article): ArticleDetail {
    if (article.title.includes('金色武器')) {
      const weapons: WeaponInfo[] = [
        { name: '鬼头刀尼珀.38', type: '手枪', dmg: '2.8', acc: '3.0', ctrl: '9.0', mag: '8' },
        { name: '刺客尼珀.38', type: '手枪', dmg: '3.1', acc: '3.2', ctrl: '8.5', mag: '8' },
        { name: '执法者P320', type: '手枪', dmg: '3.4', acc: '3.5', ctrl: '8.0', mag: '15' },
      ];
      const pages: ArticlePage[] = weapons.map((w: WeaponInfo, idx: number): ArticlePage => ({
        page: idx + 1,
        title: `${w.type}-${w.name}`,
        paragraphs: [
          `${w.name} 是游戏中的独特改款武器，拥有专属皮肤与更高属性。`,
          `获取方法：前往罪恶城军械库，完成对应挑战后即可解锁购买。`,
        ],
        attributes: [
          { label: '名称', value: w.name }, { label: '类型', value: '副武器' },
          { label: '类别', value: w.type }, { label: '伤害', value: w.dmg },
          { label: '精准度', value: w.acc }, { label: '操控', value: w.ctrl },
          { label: '弹匣容量', value: w.mag }, { label: '击发方式', value: '半自动' },
        ] as AttrItem[],
      }));
      return {
        article: article,
        intro: '本攻略汇总全部独特改款武器的位置及获取方法，帮助玩家快速收集。',
        pages: pages,
      };
    }
    return {
      article: article,
      intro: '本篇攻略由游民星空整理，涵盖关键流程与要点提示。',
      pages: [{
        page: 1,
        title: article.title,
        paragraphs: [
          article.title.replace(/[《》]/g, '') + ' —— 完整图文攻略。',
          '本攻略包含流程要点、关键位置与注意事项，帮助玩家快速达成目标。',
          '更多详细内容与高清配图，可前往游民星空官网查看原文。',
        ],
        attributes: [],
      }],
    };
  }
}
