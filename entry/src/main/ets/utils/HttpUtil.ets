/**
 * 网络请求封装
 * 对齐 Android 版 ApiManager：
 *  - 默认 baseUrl = http://router.gamersky.com/@/（接口路径末尾 6.0.0/0 为版本/渠道标识）
 *  - 登录相关接口走独立域名 http(s)://appapi2.gamersky.com
 * 支持自定义请求头（cookie / 签名）与读取响应头（Set-Cookie）
 */
import http from '@ohos.net.http';
import { BusinessError } from '@kit.BasicServicesKit';

const BASE_URL = 'http://router.gamersky.com/@/';
const UA = 'okhttp/4.9.0 (GamerskyHarmony)';

/** 请求结果（headers 用于提取 Set-Cookie） */
export interface HttpResult {
  ok: boolean;
  data: Record<string, Object> | null;
  error: string;
  headers: Record<string, string>;
  responseCode: number;
}

/** 非 JSON 响应包装（arkts 要求对象字面量必须有显式类型） */
export interface RawTextData {
  raw: string;
}

export class HttpUtil {
  /** GET（默认域名），可传 query 拼接好的 path 与自定义 header */
  static async get(path: string, headers?: Record<string, string>): Promise<HttpResult> {
    return HttpUtil.request(BASE_URL + path, http.RequestMethod.GET, undefined, headers);
  }

  /** GET 完整 URL */
  static async getUrl(url: string, headers?: Record<string, string>): Promise<HttpResult> {
    return HttpUtil.request(url, http.RequestMethod.GET, undefined, headers);
  }

  /** POST JSON（默认域名） */
  static async post(path: string, body: Object, headers?: Record<string, string>): Promise<HttpResult> {
    return HttpUtil.request(BASE_URL + path, http.RequestMethod.POST, body, headers);
  }

  /** POST JSON 完整 URL */
  static async postUrl(url: string, body: Object, headers?: Record<string, string>): Promise<HttpResult> {
    return HttpUtil.request(url, http.RequestMethod.POST, body, headers);
  }

  private static async request(
    url: string,
    method: http.RequestMethod,
    body?: Object,
    headers?: Record<string, string>
  ): Promise<HttpResult> {
    const result: HttpResult = { ok: false, data: null, error: '', headers: {}, responseCode: 0 };
    let req = http.createHttp();
    try {
      const reqHeader: Record<string, string> = {
        'User-Agent': UA,
        'Content-Type': 'application/json; charset=utf-8',
        // 服务端校验：缺少 Accept 头会返回业务错误 code=500
        'Accept': '*/*',
      };
      if (headers) {
        for (const key of Object.keys(headers)) {
          reqHeader[key] = headers[key];
        }
      }
      const options: http.HttpRequestOptions = {
        method: method,
        header: reqHeader,
        expectDataType: http.HttpDataType.STRING,
        usingCache: false,
        priority: 1,
        connectTimeout: 15000,
        readTimeout: 15000,
      };
      if (body) {
        options.extraData = JSON.stringify(body);
      }
      const response = await req.request(url, options);
      result.responseCode = response.responseCode;
      // 读取响应头（Set-Cookie 大小写可能不同）
      const respHeaders = response.header as Record<string, string>;
      if (respHeaders) {
        for (const key of Object.keys(respHeaders)) {
          result.headers[key.toLowerCase()] = respHeaders[key];
        }
      }
      if (response.responseCode >= 200 && response.responseCode < 300) {
        const text = response.result as string;
        try {
          result.data = JSON.parse(text) as Record<string, Object>;
        } catch (parseErr) {
          // 非 JSON（如 HTML 错误页），包装成文本
          const wrapped: RawTextData = { raw: text };
          result.data = JSON.parse(JSON.stringify(wrapped)) as Record<string, Object>;
        }
        result.ok = true;
      } else {
        result.error = `HTTP ${response.responseCode}`;
      }
    } catch (err) {
      const e = err as BusinessError;
      result.error = e.message || String(err);
    } finally {
      req.destroy();
    }
    return result;
  }

  /** 从响应头提取 Set-Cookie（兼容大小写与数组） */
  static extractCookie(headers: Record<string, string>): string {
    const raw = headers['set-cookie'];
    if (!raw) {
      return '';
    }
    // 可能多个 Set-Cookie 合并，取第一个完整 cookie 对（到第一个分号前）
    const first = raw.split(',')[0];
    const semi = first.indexOf(';');
    return semi > 0 ? first.substring(0, semi) : first;
  }
}
