import preferences from '@ohos.data.preferences'
import { Context } from '@kit.AbilityKit'
import { BusinessError } from '@kit.BasicServicesKit'
import { UserInfo } from '../model/UserInfoModel'

/**
 * 用户偏好设置管理类
 * 使用preferences API实现真正的持久化存储
 */
export class UserPreferences {
  private static preferences: preferences.Preferences | null = null
  private static readonly STORE_NAME = 'user_preferences'
  private static readonly KEY_USER = 'currentUser'
  private static readonly KEY_LOGGED_IN = 'isLoggedIn'

  /**
   * 初始化Preferences
   */
  static async init(context: Context): Promise<void> {
    try {
      UserPreferences.preferences = await preferences.getPreferences(context, UserPreferences.STORE_NAME)
      console.info('[UserPreferences] 初始化成功')
    } catch (err) {
      const error = err as BusinessError
      console.error('[UserPreferences] 初始化失败:', error.message)
      throw new Error(error.message)
    }
  }

  /**
   * 保存登录用户信息
   */
  static async saveUser(user: UserInfo): Promise<void> {
    if (!UserPreferences.preferences) {
      console.error('[UserPreferences] Preferences未初始化')
      return
    }
    try {
      await UserPreferences.preferences.put(UserPreferences.KEY_USER, JSON.stringify(user))
      await UserPreferences.preferences.put(UserPreferences.KEY_LOGGED_IN, true)
      await UserPreferences.preferences.flush()
      console.info('[UserPreferences] 用户信息已保存')
    } catch (err) {
      const error = err as BusinessError
      console.error('[UserPreferences] 保存用户失败:', error.message)
    }
  }

  /**
   * 获取登录用户信息
   */
  static async getUser(): Promise<UserInfo | null> {
    if (!UserPreferences.preferences) {
      console.error('[UserPreferences] Preferences未初始化')
      return null
    }
    try {
      const userStr = await UserPreferences.preferences.get(UserPreferences.KEY_USER, '')
      if (userStr && typeof userStr === 'string') {
        return JSON.parse(userStr) as UserInfo
      }
      return null
    } catch (err) {
      const error = err as BusinessError
      console.error('[UserPreferences] 获取用户失败:', error.message)
      return null
    }
  }

  /**
   * 获取登录状态
   */
  static async isLoggedIn(): Promise<boolean> {
    if (!UserPreferences.preferences) {
      console.error('[UserPreferences] Preferences未初始化')
      return false
    }
    try {
      return await UserPreferences.preferences.get(UserPreferences.KEY_LOGGED_IN, false) as boolean
    } catch (err) {
      const error = err as BusinessError
      console.error('[UserPreferences] 获取登录状态失败:', error.message)
      return false
    }
  }

  /**
   * 清除登录信息（退出登录）
   */
  static async clearUser(): Promise<void> {
    if (!UserPreferences.preferences) {
      console.error('[UserPreferences] Preferences未初始化')
      return
    }
    try {
      await UserPreferences.preferences.delete(UserPreferences.KEY_USER)
      await UserPreferences.preferences.delete(UserPreferences.KEY_LOGGED_IN)
      await UserPreferences.preferences.flush()
      console.info('[UserPreferences] 用户信息已清除')
    } catch (err) {
      const error = err as BusinessError
      console.error('[UserPreferences] 清除用户失败:', error.message)
    }
  }

  /**
   * 同步到AppStorage（用于UI响应式）
   */
  static syncToAppStorage(): void {
    // 从Preferences读取后同步到AppStorage供UI使用
    UserPreferences.getUser().then((user: UserInfo | null) => {
      if (user) {
        AppStorage.setOrCreate('currentUser', user as UserInfo | null)
        AppStorage.setOrCreate('isLoggedIn', true)
      } else {
        AppStorage.setOrCreate('currentUser', null as UserInfo | null)
        AppStorage.setOrCreate('isLoggedIn', false)
      }
    })
  }
}
