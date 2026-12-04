/**
 * UI 工具类
 * 颜色统一走资源引用 $r('app.color.xxx')，由 base/dark 两套资源自动适配浅色/深色模式。
 * 品牌色取自 Android 版 colors.xml：orange/common_red = #EB413D
 */

/** 主题颜色资源（随系统浅色/深色自动切换） */
export class ThemeColor {
  static readonly BRAND = $r('app.color.brand');
  static readonly BRAND_LIGHT = $r('app.color.brand_light');
  static readonly ACCENT = $r('app.color.accent');
  static readonly TEXT1 = $r('app.color.text_primary');
  static readonly TEXT2 = $r('app.color.text_secondary');
  static readonly TEXT3 = $r('app.color.text_tertiary');
  static readonly BG_PAGE = $r('app.color.bg_page');
  static readonly BG_CARD = $r('app.color.bg_card');
  static readonly BG_SUBTLE = $r('app.color.bg_subtle');
  static readonly BG_INPUT = $r('app.color.bg_input');
  static readonly DIVIDER = $r('app.color.divider');
  static readonly TAG_BG = $r('app.color.tag_bg');
  static readonly GRADIENT_END = $r('app.color.cover_gradient_end');
  static readonly BTN_DISABLED = $r('app.color.button_disabled');
  static readonly OVERLAY_SHADOW = $r('app.color.overlay_shadow');
  static readonly WHITE = $r('app.color.white');
}

export class UIUtils {
  /** 主题色板（封面占位，取自真实配色的柔和版本） */
  private static PALETTE: string[] = [
    '#EB413D', '#FF9F1D', '#E8453C', '#2C3E50', '#8E44AD',
    '#2980B9', '#16A085', '#D35400', '#7F8C8D', '#C0392B',
  ];

  /** 根据 key 生成稳定的封面占位色（十六进制字符串，用于 linearGradient） */
  static colorForKey(key: string): string {
    let hash = 0;
    for (let i = 0; i < key.length; i++) {
      hash = (hash * 31 + key.charCodeAt(i)) | 0;
    }
    return UIUtils.PALETTE[Math.abs(hash) % UIUtils.PALETTE.length];
  }

  /** 渐变末端色：深色模式下更深 */
  static gradientEnd(isDark: boolean): string {
    return isDark ? '#12161C' : '#2C3E50';
  }

  static firstChar(name: string): string {
    return name.length > 0 ? name.charAt(0) : '游';
  }
}
