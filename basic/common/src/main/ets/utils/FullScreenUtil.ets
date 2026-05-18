import { Context } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';

/**
 * 系统栏属性配置
 */
export interface SystemBarConfig {
  statusBarColor?: string;
  navigationBarColor?: string;
  statusBarContentColor?: string;
  navigationBarContentColor?: string;
}

/**
 * 安全区域信息
 */
export interface SafeAreaInsets {
  top: number;
  bottom: number;
  left: number;
  right: number;
}

/**
 * 沉浸式效果类型
 */
export enum ImmersiveMode {
  /** 完全隐藏系统栏 */
  HIDE_SYSTEM_BAR = 0,
  /** 全屏布局 + 自定义系统栏属性 */
  LAYOUT_FULL_SCREEN = 1,
  /** 仅隐藏状态栏 */
  HIDE_STATUS_BAR = 2,
  /** 仅隐藏导航栏 */
  HIDE_NAVIGATION_BAR = 3
}

export class FullScreenUtil {
  private windowClass: window.Window | null = null;

  /**
   * 设置沉浸式效果
   * @param ctx 上下文
   * @param mode 沉浸式模式
   * @param config 系统栏属性配置（仅 LAYOUT_FULL_SCREEN 模式有效）
   */
  async setFullScreen(ctx: Context, mode: ImmersiveMode = ImmersiveMode.LAYOUT_FULL_SCREEN,
    config?: SystemBarConfig): Promise<void> {
    try {
      this.windowClass = await window.getLastWindow(ctx);
      if (!this.windowClass) {
        console.error('[FullScreenUtil] Failed to obtain the top window.');
        return;
      }

      switch (mode) {
        case ImmersiveMode.HIDE_SYSTEM_BAR:
          await this.hideSystemBar();
          break;
        case ImmersiveMode.LAYOUT_FULL_SCREEN:
          await this.setLayoutFullScreen(config);
          break;
        case ImmersiveMode.HIDE_STATUS_BAR:
          await this.hideStatusBar();
          break;
        case ImmersiveMode.HIDE_NAVIGATION_BAR:
          await this.hideNavigationBar();
          break;
      }
    } catch (error) {
      console.error('[FullScreenUtil] setFullScreen error: ' + JSON.stringify(error));
    }
  }

  /**
   * 完全隐藏系统栏（状态栏和导航栏）
   */
  private async hideSystemBar(): Promise<void> {
    if (!this.windowClass) {
      return;
    }

    const names: Array<'status' | 'navigation'> = [];
    await this.windowClass.setWindowSystemBarEnable(names);
    console.info('[FullScreenUtil] System bars hidden.');
  }

  /**
   * 设置全屏布局 + 自定义系统栏属性
   */
  private async setLayoutFullScreen(config?: SystemBarConfig): Promise<void> {
    if (!this.windowClass) {
      return;
    }

    // 设置窗口为全屏布局
    await this.windowClass.setWindowLayoutFullScreen(true);
    console.info('[FullScreenUtil] Window layout set to full-screen mode.');

    // 设置系统栏属性
    const sysBarProps: window.SystemBarProperties = {
      statusBarColor: config?.statusBarColor || '#00000000',
      navigationBarColor: config?.navigationBarColor || '#00000000',
      statusBarContentColor: config?.statusBarContentColor || '#FFFFFF',
      navigationBarContentColor: config?.navigationBarContentColor || '#FFFFFF'
    };

    await this.windowClass.setWindowSystemBarProperties(sysBarProps);
    console.info('[FullScreenUtil] System bar properties set.');
  }

  /**
   * 仅隐藏状态栏
   */
  private async hideStatusBar(): Promise<void> {
    if (!this.windowClass) {
      return;
    }

    const names: Array<'status' | 'navigation'> = ['navigation'];
    await this.windowClass.setWindowSystemBarEnable(names);
    console.info('[FullScreenUtil] Status bar hidden.');
  }

  /**
   * 仅隐藏导航栏
   */
  private async hideNavigationBar(): Promise<void> {
    if (!this.windowClass) {
      return;
    }

    const names: Array<'status' | 'navigation'> = ['status'];
    await this.windowClass.setWindowSystemBarEnable(names);
    console.info('[FullScreenUtil] Navigation bar hidden.');
  }

  /**
   * 取消沉浸式效果，恢复默认
   */
  async exitFullScreen(ctx: Context): Promise<void> {
    try {
      this.windowClass = await window.getLastWindow(ctx); // 获取当前页面的顶部窗口
      if (!this.windowClass) {
        console.error('[FullScreenUtil] Failed to obtain the top window.');
        return;
      }

      // 取消全屏布局
      await this.windowClass.setWindowLayoutFullScreen(false);

      // 恢复系统栏显示
      const names: Array<'status' | 'navigation'> = ['status', 'navigation'];
      await this.windowClass.setWindowSystemBarEnable(names);

      // 恢复默认系统栏属性
      const sysBarProps: window.SystemBarProperties = {
        statusBarColor: '#FFFFFF',
        navigationBarColor: '#FFFFFF',
        statusBarContentColor: '#000000',
        navigationBarContentColor: '#000000'
      };
      await this.windowClass.setWindowSystemBarProperties(sysBarProps);

      console.info('[FullScreenUtil] Exited full-screen mode.');
    } catch (error) {
      console.error('[FullScreenUtil] exitFullScreen error: ' + JSON.stringify(error));
    }
  }

  /**
   * 获取安全区域 insets
   * 用于手动计算内容区域的 padding
   * @param ctx 上下文
   * @returns 安全区域信息
   */
  static async getSafeAreaInsets(ctx: Context): Promise<SafeAreaInsets> {
    try {
      const windowClass = await window.getLastWindow(ctx);
      if (!windowClass) {
        console.error('[FullScreenUtil] Failed to obtain the top window.');
        return { top: 0, bottom: 0, left: 0, right: 0 };
      }

      // 获取系统避让区域（状态栏、导航栏）
      const sysBarArea = await windowClass.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      // 获取挖孔避让区域
      const cutoutArea = await windowClass.getWindowAvoidArea(window.AvoidAreaType.TYPE_CUTOUT);

      return {
        top: sysBarArea.topRect.height,
        bottom: sysBarArea.bottomRect.height,
        left: Math.max(cutoutArea.leftRect.width, cutoutArea.rightRect.width),
        right: Math.max(cutoutArea.leftRect.width, cutoutArea.rightRect.width)
      };
    } catch (error) {
      console.error('[FullScreenUtil] getSafeAreaInsets error: ' + JSON.stringify(error));
      return { top: 0, bottom: 0, left: 0, right: 0 };
    }
  }
}

export const fullScreenUtil = new FullScreenUtil();
