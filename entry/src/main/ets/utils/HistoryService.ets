/**
 * 历史记录服务（在线优先 + 本地持久化兜底，按账号隔离）
 *
 * 在线（登录且有 cookie）：
 *  - 拉取：GET userData/GetReadRecordList?pageIndex=&pageSize= → listElements
 *  - 上报：POST userData/read  {contentUrl, readSeconds, bookMarkPosition}
 *  - 清空：GET userData/clearReadRecods
 *  - 本地始终镜像一份，网络失败时用本地数据（离线可用）
 * 本地（游客 / 本地账号 / 在线失败）：
 *  - preferences 持久化，key 前缀带账号（游客 __guest__）
 * 登录时本地记录可批量同步（SyncRecords），当前版本以「拉取服务端 + 本地镜像」为主。
 */
import dataPreferences from '@ohos.data.preferences';
import { BrowseHistory } from '../model/Models';
import { AuthService } from './AuthService';
import { HttpUtil, HttpResult } from './HttpUtil';

const PREF_NAME: string = 'gamersky_history';
const SEARCH_PREFIX: string = 'search_';
const BROWSE_PREFIX: string = 'browse_';
const MAX_SEARCH: number = 20;
const MAX_BROWSE: number = 100;

/** 在线历史拉取结果 */
export interface HistoryResult {
  list: BrowseHistory[];
  fromNetwork: boolean;
}

/** 上报浏览记录的请求体 */
export interface ReadRecordBody {
  contentUrl: string;
  readSeconds: number;
  bookMarkPosition: number;
}

export class HistoryService {
  private static prefs: dataPreferences.Preferences | undefined = undefined;

  static async init(context: Context): Promise<void> {
    if (HistoryService.prefs) {
      return;
    }
    await AuthService.init(context);
    HistoryService.prefs = await dataPreferences.getPreferences(context, PREF_NAME);
  }

  private static getPrefs(): dataPreferences.Preferences {
    if (!HistoryService.prefs) {
      throw new Error('HistoryService 未初始化');
    }
    return HistoryService.prefs!;
  }

  private static searchKey(): string { return SEARCH_PREFIX + AuthService.historyOwner(); }
  private static browseKey(): string { return BROWSE_PREFIX + AuthService.historyOwner(); }

  /* ---------- 搜索历史（本地，按账号隔离） ---------- */

  static async getSearchHistory(): Promise<string[]> {
    const json: string = await HistoryService.getPrefs().get(HistoryService.searchKey(), '[]') as string;
    return json ? JSON.parse(json) as string[] : [];
  }

  static async addSearchHistory(keyword: string): Promise<void> {
    const kw = keyword.trim();
    if (!kw) { return; }
    const list = await HistoryService.getSearchHistory();
    const next = [kw, ...list.filter((h: string) => h !== kw)].slice(0, MAX_SEARCH);
    await HistoryService.getPrefs().put(HistoryService.searchKey(), JSON.stringify(next));
    await HistoryService.getPrefs().flush();
  }

  static async removeSearchHistory(keyword: string): Promise<void> {
    const list = await HistoryService.getSearchHistory();
    const next = list.filter((h: string) => h !== keyword);
    await HistoryService.getPrefs().put(HistoryService.searchKey(), JSON.stringify(next));
    await HistoryService.getPrefs().flush();
  }

  static async clearSearchHistory(): Promise<void> {
    await HistoryService.getPrefs().put(HistoryService.searchKey(), '[]');
    await HistoryService.getPrefs().flush();
  }

  /* ---------- 浏览历史：本地镜像 ---------- */

  static async getLocalBrowse(): Promise<BrowseHistory[]> {
    const json: string = await HistoryService.getPrefs().get(HistoryService.browseKey(), '[]') as string;
    const list: BrowseHistory[] = json ? JSON.parse(json) as BrowseHistory[] : [];
    return list.sort((a: BrowseHistory, b: BrowseHistory) => b.timestamp - a.timestamp);
  }

  private static async writeLocalBrowse(list: BrowseHistory[]): Promise<void> {
    await HistoryService.getPrefs().put(HistoryService.browseKey(), JSON.stringify(list.slice(0, MAX_BROWSE)));
    await HistoryService.getPrefs().flush();
  }

  /* ---------- 浏览历史：在线优先 ---------- */

  /** 拉取历史：在线账号走服务端，失败/未登录用本地 */
  static async getBrowseHistory(): Promise<HistoryResult> {
    const session = AuthService.getSession();
    if (session.loggedIn && session.source === 'online' && session.cookie) {
      const res: HttpResult = await HttpUtil.get(
        `userData/GetReadRecordList/6.0.0/0?pageIndex=1&pageSize=${MAX_BROWSE}`,
        { 'cookie': session.cookie }
      );
      if (res.ok && res.data && Number(res.data['code']) === 0) {
        const elements = res.data['listElements'] as Object[] | undefined;
        if (elements) {
          const list = elements.map((e: Object) => HistoryService.parseElement(e as Record<string, Object>));
          await HistoryService.writeLocalBrowse(list); // 镜像到本地
          return { list: list, fromNetwork: true };
        }
      }
    }
    return { list: await HistoryService.getLocalBrowse(), fromNetwork: false };
  }

  /** 兼容旧调用：只返回列表 */
  static async getBrowseList(): Promise<BrowseHistory[]> {
    return (await HistoryService.getBrowseHistory()).list;
  }

  /** 添加浏览记录：本地镜像 + 在线上报 */
  static async addBrowseHistory(item: BrowseHistory): Promise<void> {
    if (!item.url) { return; }
    // 本地镜像
    const local = await HistoryService.getLocalBrowse();
    const next = [item, ...local.filter((it: BrowseHistory) => it.url !== item.url)].slice(0, MAX_BROWSE);
    await HistoryService.writeLocalBrowse(next);
    // 在线上报（真实接口）
    const session = AuthService.getSession();
    if (session.loggedIn && session.source === 'online' && session.cookie) {
      const body: ReadRecordBody = {
        contentUrl: item.url,
        readSeconds: 5,
        bookMarkPosition: 0,
      };
      await HttpUtil.post('userData/read/6.0.0/0', body, { 'cookie': session.cookie });
    }
  }

  /** 删除单条（本地镜像移除；在线接口无单删，仅本地生效） */
  static async removeBrowseHistory(url: string): Promise<void> {
    const local = (await HistoryService.getLocalBrowse()).filter((it: BrowseHistory) => it.url !== url);
    await HistoryService.writeLocalBrowse(local);
  }

  /** 清空：本地 + 在线 */
  static async clearBrowseHistory(): Promise<void> {
    await HistoryService.writeLocalBrowse([]);
    const session = AuthService.getSession();
    if (session.loggedIn && session.source === 'online' && session.cookie) {
      await HttpUtil.get('userData/clearReadRecods/6.0.0/0', { 'cookie': session.cookie });
    }
  }

  /** 把 ElementListBean 列表元素转成 BrowseHistory */
  private static parseElement(e: Record<string, Object>): BrowseHistory {
    const thumbs = e['thumbnailUrls'] as string[] | undefined;
    const cover = thumbs && thumbs.length > 0 ? thumbs[0] : '';
    const url = String(e['contentUrl'] || '');
    const title = String(e['title'] || '');
    return {
      url: url,
      title: title,
      cover: cover,
      type: HistoryService.guessType(url),
      extra: String(e['subtitle'] || e['description'] || ''),
      timestamp: HistoryService.parseTime(e['publishTime'] || e['publishTimeCaption']),
    };
  }

  private static guessType(url: string): 'article' | 'game' | 'video' {
    if (url.includes('/v/') || url.includes('video')) { return 'video'; }
    if (url.includes('game') || url.includes('gongLueJi')) { return 'game'; }
    return 'article';
  }

  private static parseTime(v: Object | undefined): number {
    if (v === undefined || v === null) { return Date.now(); }
    const s = String(v);
    const ts = Date.parse(s);
    return isNaN(ts) ? Date.now() : ts;
  }
}
