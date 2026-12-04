/**
 * 账号服务（真实登录优先 + 本地账号兜底）
 *
 * 真实链路（AuthApi）：
 *  - sendSmsCode → loginBySms → Set-Cookie（历史接口凭证）
 *  - 沙箱/真机收不到短信或接口失败时，降级到本地账号（手机号+密码，preferences 持久化）
 *  - CheckLogin 可在启动时校验服务端登录态是否仍有效
 * 会话存 AppStorage('session') + preferences，UI 响应式感知。
 * 历史空间：登录账号用手机号，游客用 __guest__。
 */
import dataPreferences from '@ohos.data.preferences';
import { AppUser, UserSession, LoginSource } from '../model/Models';
import { AuthApi, LoginApiResult } from './AuthApi';

const PREF_NAME: string = 'gamersky_account';
const KEY_USERS: string = 'users';
const KEY_SESSION: string = 'session';
export const GUEST_KEY: string = '__guest__';

/** 空会话 */
function emptySession(): UserSession {
  return { loggedIn: false, phone: '', nickname: '', source: 'guest', cookie: '', userId: '', avatar: '' };
}

export interface AuthResult {
  ok: boolean;
  message: string;
  source?: LoginSource;
  user?: AppUser;
}

export class AuthService {
  private static prefs: dataPreferences.Preferences | undefined = undefined;

  static async init(context: Context): Promise<void> {
    if (AuthService.prefs) {
      return;
    }
    AuthService.prefs = await dataPreferences.getPreferences(context, PREF_NAME);
    const sessionJson: string = await AuthService.prefs.get(KEY_SESSION, '') as string;
    let session: UserSession = sessionJson ? AuthService.parseSession(sessionJson) : emptySession();
    // 兼容旧版会话（缺字段）
    session = AuthService.normalize(session);
    AppStorage.setOrCreate('session', session);
  }

  private static parseSession(json: string): UserSession {
    try {
      return JSON.parse(json) as UserSession;
    } catch (e) {
      return emptySession();
    }
  }

  private static normalize(s: UserSession): UserSession {
    return {
      loggedIn: !!s.loggedIn,
      phone: s.phone || '',
      nickname: s.nickname || '',
      source: s.source || 'local',
      cookie: s.cookie || '',
      userId: s.userId || '',
      avatar: s.avatar || '',
    };
  }

  private static getPrefs(): dataPreferences.Preferences {
    if (!AuthService.prefs) {
      throw new Error('AuthService 未初始化');
    }
    return AuthService.prefs!;
  }

  private static async readUsers(): Promise<AppUser[]> {
    const json: string = await AuthService.getPrefs().get(KEY_USERS, '[]') as string;
    return json ? JSON.parse(json) as AppUser[] : [];
  }

  private static async writeUsers(users: AppUser[]): Promise<void> {
    await AuthService.getPrefs().put(KEY_USERS, JSON.stringify(users));
    await AuthService.getPrefs().flush();
  }

  static getSession(): UserSession {
    const stored = AppStorage.get('session') as UserSession | undefined;
    return stored ? AuthService.normalize(stored) : emptySession();
  }

  private static async writeSession(session: UserSession): Promise<void> {
    const norm = AuthService.normalize(session);
    await AuthService.getPrefs().put(KEY_SESSION, JSON.stringify(norm));
    await AuthService.getPrefs().flush();
    AppStorage.setOrCreate('session', norm);
  }

  private static validPhone(phone: string): boolean {
    return /^1\d{10}$/.test(phone);
  }

  /* ---------- 真实在线登录 ---------- */

  /** 发送短信验证码（真实接口） */
  static async sendCode(phone: string): Promise<AuthResult> {
    if (!AuthService.validPhone(phone.trim())) {
      return { ok: false, message: '请输入正确的 11 位手机号' };
    }
    const res = await AuthApi.sendSmsCode(phone.trim());
    return { ok: res.ok, message: res.message };
  }

  /** 短信验证码登录（真实接口），失败不自动降级（由 UI 决定是否用本地兜底） */
  static async loginOnline(phone: string, code: string, installTime: number): Promise<AuthResult> {
    if (!AuthService.validPhone(phone.trim())) {
      return { ok: false, message: '请输入正确的 11 位手机号' };
    }
    const res: LoginApiResult = await AuthApi.loginBySms(phone.trim(), code, installTime);
    if (!res.ok) {
      return { ok: false, message: res.message };
    }
    await AuthService.writeSession({
      loggedIn: true,
      phone: phone.trim(),
      nickname: res.nickname || ('游民_' + phone.substring(phone.length - 4)),
      source: 'online',
      cookie: res.cookie,
      userId: res.userId,
      avatar: res.avatar,
    });
    return { ok: true, message: '登录成功', source: 'online' };
  }

  /** 启动时校验服务端登录态是否仍有效（无效则清除在线会话） */
  static async verifyOnlineSession(): Promise<void> {
    const session = AuthService.getSession();
    if (session.source === 'online' && session.cookie) {
      const valid = await AuthApi.checkLogin(session.cookie);
      if (!valid) {
        await AuthService.writeSession(emptySession());
      }
    }
  }

  /** 退出登录（服务端 + 本地） */
  static async logout(): Promise<void> {
    const session = AuthService.getSession();
    if (session.source === 'online' && session.cookie) {
      await AuthApi.logout(session.cookie);
    }
    await AuthService.writeSession(emptySession());
  }

  /* ---------- 本地账号兜底 ---------- */

  static async register(phone: string, password: string): Promise<AuthResult> {
    const p = phone.trim();
    if (!AuthService.validPhone(p)) {
      return { ok: false, message: '请输入正确的 11 位手机号' };
    }
    if (password.length < 6) {
      return { ok: false, message: '密码至少 6 位' };
    }
    const users = await AuthService.readUsers();
    if (users.some((u: AppUser) => u.phone === p)) {
      return { ok: false, message: '该手机号已注册，请直接登录' };
    }
    const user: AppUser = { phone: p, password: password, nickname: '游民_' + p.substring(p.length - 4), registerTime: Date.now() };
    users.push(user);
    await AuthService.writeUsers(users);
    await AuthService.writeSession({
      loggedIn: true, phone: p, nickname: user.nickname, source: 'local', cookie: '', userId: '', avatar: '',
    });
    return { ok: true, message: '注册成功', source: 'local', user: user };
  }

  static async loginLocal(phone: string, password: string): Promise<AuthResult> {
    const p = phone.trim();
    if (!AuthService.validPhone(p)) {
      return { ok: false, message: '请输入正确的 11 位手机号' };
    }
    const users = await AuthService.readUsers();
    const user = users.find((u: AppUser) => u.phone === p);
    if (!user) {
      return { ok: false, message: '账号不存在，请先注册' };
    }
    if (user.password !== password) {
      return { ok: false, message: '密码错误' };
    }
    await AuthService.writeSession({
      loggedIn: true, phone: p, nickname: user.nickname, source: 'local', cookie: '', userId: '', avatar: '',
    });
    return { ok: true, message: '登录成功', source: 'local', user: user };
  }

  /** 历史空间 key */
  static historyOwner(): string {
    const s = AuthService.getSession();
    return s.loggedIn && s.phone ? s.phone : GUEST_KEY;
  }

  static isLoggedIn(): boolean {
    return AuthService.getSession().loggedIn;
  }

  static isOnline(): boolean {
    return AuthService.getSession().source === 'online';
  }
}
