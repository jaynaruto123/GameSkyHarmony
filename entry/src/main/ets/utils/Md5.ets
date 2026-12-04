/**
 * MD5 签名工具（基于 HarmonyOS 官方 cryptoFramework）
 * 对齐 APK 的 Md5Utils.setMD5，用于 fhSendCode 等接口的 sign 参数。
 * 使用系统加密框架，签名正确性有官方保证，避免手写算法的边界错误。
 */
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { util } from '@kit.ArkTS';

export class Md5 {
  /** 计算字符串的 MD5，返回 32 位小写十六进制串 */
  static async digest(input: string): Promise<string> {
    const encoder = new util.TextEncoder();
    const data: Uint8Array = encoder.encodeInto(input);
    const md = cryptoFramework.createMd('MD5');
    await md.update({ data: data });
    const digest = await md.digest();
    // digest.data 是字节数组，转十六进制小写
    let hex = '';
    const bytes: Uint8Array = digest.data;
    for (let i = 0; i < bytes.length; i++) {
      const b = bytes[i] & 0xff;
      hex += (b < 16 ? '0' : '') + b.toString(16);
    }
    return hex;
  }
}
