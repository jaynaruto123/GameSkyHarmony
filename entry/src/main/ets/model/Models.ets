/**
 * 游民星空鸿蒙版 - 数据模型
 * 严格对齐 Android 版（com.gamersky）反编译得到的数据结构
 */

/**
 * 游戏攻略集（对应接口 ElementListBean.ListElementsBean，type=gongLueJi_GuanZhu）
 * 攻略首页列表的每一项：一个游戏 + 封面 + "XXX 篇攻略"
 */
export interface GameSet {
  /** 游戏名（title） */
  title: string;
  /** 攻略数量文案，如 "2526 篇攻略"（subtitle） */
  subtitle: string;
  /** 封面图 URL（thumbnailUrls[0]） */
  cover: string;
  /** 攻略集 H5 页面地址（contentUrl） */
  url: string;
}

/**
 * 攻略文章（对应 type=wenZhangTiaoMu）
 * 搜索结果 / 游戏攻略集内的文章条目
 */
export interface Article {
  /** 文章标题 */
  title: string;
  /** 缩略图 URL */
  cover: string;
  /** 文章地址 */
  url: string;
  /** 可选：发布时间 */
  publishTime?: string;
}

/** 顶部频道（对应接口 strategyLibraryHomePage/index 返回的 channels） */
export interface Channel {
  caption: string;
  channelId: number;
  contentUrl?: string;
}

/**
 * 攻略详情页的分页（对应游民星空图文攻略分页结构）
 */
export interface ArticlePage {
  page: number;
  title: string;
  paragraphs: string[];
  /** 属性表（可选，如武器属性） */
  attributes: AttrItem[];
}

/** 属性表条目 */
export interface AttrItem {
  label: string;
  value: string;
}

/** 攻略详情聚合 */
export interface ArticleDetail {
  article: Article;
  intro: string;
  pages: ArticlePage[];
}

/** 搜索历史 */
export interface SearchHistory {
  keyword: string;
  timestamp: number;
}

/**
 * 用户账号（本地账号体系）
 * 说明：APK 真实登录走 auth/fhLogin（手机号+短信验证码），需服务端签名与登录态 token，
 * 沙箱无法接收短信验证码，故采用本地账号体系：手机号注册/登录，凭据本地持久化，
 * 历史记录按账号隔离。手机号作为账号唯一标识。
 */
export interface AppUser {
  /** 手机号（账号唯一标识） */
  phone: string;
  /** 密码（示例做本地校验，真实环境应后端校验 + 加盐哈希） */
  password: string;
  /** 昵称，默认 "游民_" + 手机号后4位 */
  nickname: string;
  /** 注册时间戳 */
  registerTime: number;
}

/** 登录来源：online=真实服务端(短信验证码) local=本地账号 guest=游客 */
export type LoginSource = 'online' | 'local' | 'guest';

/** 当前登录会话（持久化到 AppStorage / Preferences） */
export interface UserSession {
  /** 是否已登录 */
  loggedIn: boolean;
  /** 当前账号手机号，未登录为空 */
  phone: string;
  /** 当前昵称 */
  nickname: string;
  /** 登录来源 */
  source: LoginSource;
  /** 服务端登录态 cookie（真实登录时有值，用于历史接口） */
  cookie: string;
  /** 服务端用户ID */
  userId: string;
  /** 头像URL */
  avatar: string;
}

/**
 * 浏览历史条目（攻略/游戏/视频统一记录）
 * 按账号隔离存储，key 为 contentUrl（去重）
 */
export interface BrowseHistory {
  /** 内容唯一标识（url） */
  url: string;
  /** 标题 */
  title: string;
  /** 封面图 */
  cover: string;
  /** 类型：article=图文攻略 game=游戏攻略集 video=视频攻略 */
  type: 'article' | 'game' | 'video';
  /** 附加信息（如攻略篇数、来源） */
  extra: string;
  /** 浏览时间戳 */
  timestamp: number;
}

/**
 * 视频攻略
 * 游民星空视频攻略的结构：图文文章 + 第三方平台视频嵌入（B站/优酷）
 * videoUrl 为可直接用鸿蒙 Video 组件播放的 MP4/HLS 地址（如有），
 * embedUrl 为第三方播放器页面（B站/优酷），用 WebView 加载
 */
export interface VideoGuide {
  /** 视频标题 */
  title: string;
  /** 封面图 */
  cover: string;
  /** 文章页面地址 */
  articleUrl: string;
  /** 可直接播放的视频地址（MP4/HLS），为空则走 WebView */
  videoUrl: string;
  /** 第三方嵌入播放器地址（B站/优酷），videoUrl 为空时使用 */
  embedUrl: string;
  /** 视频来源平台：B站 / 优酷 / 游民星空 */
  source: string;
  /** 时长文案 */
  duration: string;
}

/** 武器属性（攻略详情内的结构化数据） */
export interface WeaponInfo {
  name: string;
  type: string;
  dmg: string;
  acc: string;
  ctrl: string;
  mag: string;
}

/**
 * 在线正文（来自 postPage/index 接口）
 * 用于原生取正文 + 本地 HTML 渲染，绕开远程 H5 页的不稳定渲染链路。
 */
export interface OnlineArticle {
  /** 正文 HTML（contentInHtml，图片已是绝对 URL） */
  contentHtml: string;
  /** 标题 */
  title: string;
  /** 各页名称（长度即总页数） */
  pageNames: string[];
  /** 当前页序号（pageIndex，0-based） */
  pageIndex: number;
  /** 是否取到有效正文 */
  ok: boolean;
}

/** 正文块类型 */
export type ContentBlockType = 'text' | 'heading' | 'image' | 'link';

/**
 * 解析后的正文块（用于原生 Text/Image 渲染，绕开 WebView）
 */
export interface ContentBlock {
  type: ContentBlockType;
  /** text/heading/link 的显示文本 */
  text: string;
  /** image 的图片地址 */
  url: string;
  /** link 的跳转地址 */
  href: string;
}

