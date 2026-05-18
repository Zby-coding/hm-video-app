import { UserInfo, UserPreferences } from 'common'
import { HMRouterMgr } from '@hadss/hmrouter'

/**
 * 我的 - 个人中心组件
 */
@ComponentV2
export struct ProfilePage {
  @Local currentUser: UserInfo | null = null

  aboutToAppear(): void {
    const user = AppStorage.get<UserInfo>('currentUser')
    this.currentUser = (user !== undefined) ? user : null
  }

  logout() {
    AppStorage.setOrCreate('currentUser', null as UserInfo | null)
    AppStorage.setOrCreate('isLoggedIn', false)
    // 使用Preferences清除持久化数据
    UserPreferences.clearUser()
    HMRouterMgr.push({ pageUrl: 'LoginView' })
  }

  build() {
    Column() {
      // 用户信息卡片
      Column({ space: 12 }) {
        // 头像
        Circle()
          .width(80)
          .height(80)
          .fill('#FF6B35')
          .margin({ top: 20 })

        // 昵称
        Text(this.currentUser?.nickName || '慢脚用户')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#1D110C')

        // 简介
        Text(this.currentUser?.userAccount ? `账号: ${this.currentUser.userAccount}` : '发现生活之美')
          .fontSize(14)
          .fontColor('rgba(29, 17, 12, 0.6)')
      }
      .width('100%')
      .backgroundColor('#FFFFFF')
      .borderRadius(16)
      .padding({ bottom: 20 })
      .margin({ left: 16, right: 16, top: 20 })

      // 功能列表
      Column() {
        this.MenuItem('我的收藏', '❤️')
        this.MenuItem('浏览历史', '🕐')
        this.MenuItem('设置', '⚙️')
        this.MenuItem('帮助与反馈', '❓')
        this.MenuItem('退出登录', '🚪', true)
      }
      .layoutWeight(1)
      .padding({ top: 16 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFF9F6')
  }

  @Builder
  MenuItem(title: string, icon: string, isLogout: boolean = false) {
    Row({ space: 12 }) {
      Text(icon)
        .fontSize(20)
      Text(title)
        .fontSize(16)
        .fontColor(isLogout ? '#FF5100' : '#333')
        .fontWeight(isLogout ? FontWeight.Medium : FontWeight.Normal)
        .layoutWeight(1)
      Text('›')
        .fontSize(20)
        .fontColor('#999')
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#FFFFFF')
    .borderRadius(8)
    .margin({ left: 16, right: 16, bottom: 8 })
    .onClick(() => {
      if (isLogout) {
        this.logout()
      } else {
        console.log('点击:', title)
      }
    })
  }
}
