import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { HMRouterMgr } from '@hadss/hmrouter';
import { initAxiosUtil, UserPreferences } from 'common';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      hilog.error(DOMAIN, 'testTag', 'Failed to set colorMode. Cause: %{public}s', JSON.stringify(err));
    }
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');

    // 初始化网络请求工具
    initAxiosUtil(this.context, 'https://api.mmp.cc/api/');
  }

  /**
   * 初始化用户偏好设置
   * 必须在页面加载前完成
   */
  private async initUserPreferences(): Promise<void> {
    try {
      await UserPreferences.init(this.context);
      // 检查是否已有登录用户
      const isLoggedIn = await UserPreferences.isLoggedIn();
      const savedUser = await UserPreferences.getUser();

      if (isLoggedIn && savedUser) {
        AppStorage.setOrCreate('currentUser', savedUser);
        AppStorage.setOrCreate('isLoggedIn', true);
        hilog.info(DOMAIN, 'testTag', 'User already logged in: %{public}s', savedUser.userAccount ?? '');
      } else {
        AppStorage.setOrCreate('isLoggedIn', false);
        hilog.info(DOMAIN, 'testTag', 'No saved user, showing login');
      }
    } catch (err) {
      const error = err as Error;
      hilog.error(DOMAIN, 'testTag', 'UserPreferences init failed: %{public}s', error.message);
      AppStorage.setOrCreate('isLoggedIn', false);
    }
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // Main window is created, set main page for this ability
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');
    HMRouterMgr.init({ context: this.context })
    // 设置全局沉浸式效果
    this.setImmersiveMode(windowStage);

    // 等待用户偏好设置初始化完成后再加载页面
    this.initUserPreferences().then(() => {
      windowStage.loadContent('pages/Index', (err) => {
        if (err.code) {
          hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
          return;
        }
        hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
      });
    });
  }

  /**
   * 设置全局沉浸式效果 - 完全隐藏状态栏和导航栏
   */
  private setImmersiveMode(windowStage: window.WindowStage): void {
    windowStage.getMainWindow((err: BusinessError, mainWindow) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to obtain the main window. Cause: %{public}s', JSON.stringify(err));
        return;
      }

      // 隐藏状态栏和导航栏（传入空数组完全隐藏）
      mainWindow.setWindowSystemBarEnable([])
        .then(() => {
          hilog.info(DOMAIN, 'testTag', 'Succeeded in hiding system bars.');
        })
        .catch((err: BusinessError) => {
          hilog.error(DOMAIN, 'testTag', 'Failed to hide system bars. Cause: %{public}s', JSON.stringify(err));
        });

      // 设置窗口为全屏布局
      mainWindow.setWindowLayoutFullScreen(true)
        .then(() => {
          hilog.info(DOMAIN, 'testTag', 'Succeeded in setting the window layout to full-screen mode.');
        })
        .catch((err: BusinessError) => {
          hilog.error(DOMAIN, 'testTag', 'Failed to set the window layout to full-screen mode. Cause: %{public}s',
            JSON.stringify(err));
        });
    });
  }

  onWindowStageDestroy(): void {
    // Main window is destroyed, release UI related resources
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    // Ability has brought to foreground
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    // Ability has back to background
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
  }
}