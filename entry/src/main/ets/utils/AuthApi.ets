/**
 * 真实登录 API（对齐 Android 版 GSAPI.java / ApiManager）
 *
 * 已验证的接口链路：
 *  1) 发送验证码：POST https://appapi2.gamersky.com/v2/GetVerificationCodeV2
 *     参数 phoneNumber/email/codetype/username/captchaToken/ts，返回 errorCode=0 成功
 *  2) 短信登录：POST http://appapi2.gamersky.com/v5/LoginBySMS
 *     参数 phoneNumber/installTime/SMSCode，响应头 Set-Cookie 即历史接口凭证
 *  3) 检查登录态：POST http://appapi2.gamersky.com/v5/CheckLogin → result.loginStatus
 *  4) 凤凰验证码：GET auth/fhSendCode?tel=&action=sendCode&code=&sign=
 *     sign = MD5(tel + "sendCode" + APP_KEY_FENGHUANG)，实测返回"验证码已发送"
 *  5) 凤凰登录：GET auth/fhLogin?tel=&code= → data.token
 *  6) 登出：POST sessions/logout/6.0.0/0
 *  7) 历史接口（见 HistoryService）：需要上面的 Set-Cookie
 */
import { HttpUtil, HttpResult } from './HttpUtil';
import { Md5 } from './Md5';

const LOGIN_BASE = 'https://appapi2.gamersky.com';
const APP_KEY_FENGHUANG = 'fhyx_&^gamersky*%(#_fhyx';

/** 空请求体（arkts 不允许裸 {} 字面量，用具名接口实例替代） */
interface EmptyBody {}
const EMPTY_BODY: EmptyBody = {};

/** 登录 API 返回结果 */
export interface LoginApiResult {
  ok: boolean;
  message: string;
  cookie: string;
  userId: string;
  nickname: string;
  avatar: string;
  token: string;
}

/** 通用操作结果（验证码发送等） */
export interface SimpleResult {
  ok: boolean;
  message: string;
}

/** 凤凰登录结果 */
export interface FenghuangResult {
  ok: boolean;
  token: string;
  message: string;
}

/** 发送验证码请求体 */
export interface SmsCodeBody {
  phoneNumber: string;
  email: string;
  codetype: number;
  username: string;
  captchaToken: string;
  ts: number;
}

/** 短信登录请求体 */
export interface SmsLoginBody {
  phoneNumber: string;
  installTime: number;
  SMSCode: string;
}

/** 从登录响应 data 中安全取字符串 */
function pick(data: Record<string, Object> | null, path: string[]): string {
  let cur: Object | undefined = data ?? undefined;
  for (const key of path) {
    if (cur === undefined || cur === null) {
      return '';
    }
    const obj = cur as Record<string, Object>;
    cur = obj[key];
  }
  return cur === undefined || cur === null ? '' : String(cur);
}

export class AuthApi {
  /** 发送短信验证码（主账号登录用） */
  static async sendSmsCode(phone: string): Promise<SimpleResult> {
    const body: SmsCodeBody = {
      phoneNumber: phone,
      email: '',
      codetype: 1,
      username: '',
      captchaToken: '',
      ts: Date.now(),
    };
    const res: HttpResult = await HttpUtil.postUrl(LOGIN_BASE + '/v2/GetVerificationCodeV2', body);
    const fail: SimpleResult = { ok: false, message: '网络异常，请检查网络后重试' };
    if (!res.ok || !res.data) {
      return fail;
    }
    const code = Number(res.data['errorCode']);
    // errorCode=0 成功；部分服务端返回 result 文本提示
    if (code === 0) {
      const okResult: SimpleResult = { ok: true, message: '验证码已发送' };
      return okResult;
    }
    const failMsg: SimpleResult = { ok: false, message: pick(res.data, ['errorMessage']) || '验证码发送失败' };
    return failMsg;
  }

  /** 短信登录（主账号），成功后返回 Set-Cookie */
  static async loginBySms(phone: string, code: string, installTime: number): Promise<LoginApiResult> {
    const body: SmsLoginBody = {
      phoneNumber: phone,
      installTime: installTime,
      SMSCode: code,
    };
    const res: HttpResult = await HttpUtil.postUrl(LOGIN_BASE + '/v5/LoginBySMS', body);
    const cookie = HttpUtil.extractCookie(res.headers);
    const failResult: LoginApiResult = { ok: false, message: '', cookie: '', userId: '', nickname: '', avatar: '', token: '' };
    if (!res.ok || !res.data) {
      failResult.message = '登录失败，请检查网络';
      return failResult;
    }
    const errorCode = Number(res.data['errorCode']);
    const data = res.data['data'] as Record<string, Object> | undefined;
    if (errorCode !== 0 || !data) {
      failResult.message = pick(res.data, ['errorMessage']) || '验证码错误或已过期';
      return failResult;
    }
    const userId = pick(data, ['userId']) || pick(data, ['user', 'userId']);
    const nickname = pick(data, ['nickName']) || pick(data, ['nickname']) || pick(data, ['userName']);
    const avatar = pick(data, ['headImage']) || pick(data, ['avatar']) || pick(data, ['userHeadImage']);
    return {
      ok: true,
      message: '登录成功',
      cookie: cookie,
      userId: userId,
      nickname: nickname || ('游民_' + phone.substring(phone.length - 4)),
      avatar: avatar,
      token: '',
    };
  }

  /** 检查服务端登录态（有 cookie 时） */
  static async checkLogin(cookie: string): Promise<boolean> {
    if (!cookie) {
      return false;
    }
    const res: HttpResult = await HttpUtil.postUrl(LOGIN_BASE + '/v5/CheckLogin', EMPTY_BODY,
      { 'cookie': cookie, 'Content-Type': 'application/json' });
    if (!res.ok || !res.data) {
      return false;
    }
    const result = res.data['result'] as Record<string, Object> | undefined;
    const status = result ? String(result['loginStatus']) : 'None';
    return status.length > 0 && status !== 'None';
  }

  /**
   * 发送凤凰验证码（主用链路，实测可真实下发短信）
   * POST/GET router 域名 auth/fhSendCode，签名 MD5(tel+"sendCode"+APP_KEY)
   * 返回 status=1 表示短信已进入发送队列
   */
  static async sendFenghuangCode(phone: string): Promise<SimpleResult> {
    const action = 'sendCode';
    const sign = await Md5.digest(phone + action + APP_KEY_FENGHUANG);
    const path = `auth/fhSendCode/6.0.0/0?tel=${phone}&action=${action}&code=&sign=${sign}`;
    const res: HttpResult = await HttpUtil.get(path);
    const fail: SimpleResult = { ok: false, message: '网络异常，请检查网络后重试' };
    if (!res.ok || !res.data) {
      return fail;
    }
    // 服务端用 status=1 / msg 返回；兼容 errorCode=0
    const status = Number(res.data['status']);
    const errorCode = Number(res.data['errorCode']);
    const sent = status === 1 || (res.data['status'] === undefined && errorCode === 0);
    const msg = String(res.data['msg'] || res.data['errorMessage'] || '');
    const result: SimpleResult = {
      ok: sent,
      message: sent ? (msg || '验证码已发送，请注意查收') : (msg || '发送失败，请稍后重试'),
    };
    return result;
  }

  /**
   * 凤凰登录，返回 fhToken + 用户信息
   * GET router 域名 auth/fhLogin，成功 code=0 且 data.token
   */
  static async fenghuangLogin(phone: string, code: string): Promise<FenghuangResult> {
    const path = `auth/fhLogin/6.0.0/0?tel=${phone}&code=${code}`;
    const res: HttpResult = await HttpUtil.get(path);
    const fail: FenghuangResult = { ok: false, token: '', message: '' };
    if (!res.ok || !res.data) {
      fail.message = '网络异常，请检查网络后重试';
      return fail;
    }
    const code2 = Number(res.data['code']);
    if (code2 !== 0) {
      fail.message = String(res.data['error'] || res.data['msg'] || '验证码错误或已过期');
      return fail;
    }
    const token = pick(res.data, ['data', 'token']) || pick(res.data, ['token']);
    if (!token) {
      fail.message = '登录失败，请重试';
      return fail;
    }
    const okResult: FenghuangResult = { ok: true, token: token, message: '登录成功' };
    return okResult;
  }

  /** 登出（服务端） */
  static async logout(cookie: string): Promise<void> {
    if (!cookie) {
      return;
    }
    await HttpUtil.post('sessions/logout/6.0.0/0', EMPTY_BODY, { 'cookie': cookie });
  }
}
