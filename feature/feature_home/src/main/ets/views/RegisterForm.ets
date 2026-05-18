import { LoginViewModel } from '../viewmodel/LoginViewModel'

/**
 * 注册表单组件
 */
@ComponentV2
export struct RegisterForm {
  @Param viewModel: LoginViewModel = new LoginViewModel()

  build() {
    Column({ space: 14 }) {
      // 账号输入
      this.PremiumInputField(
        '账号',
        '请输入用户的账号',
        this.viewModel.userAccount,
        (value: string) => {
          this.viewModel.userAccount = value
        }
      )

      // 密码输入
      this.PremiumPasswordField()

      // 昵称输入
      this.PremiumInputField(
        '昵称',
        '请输入昵称',
        this.viewModel.nickName,
        (value: string) => {
          this.viewModel.nickName = value
        }
      )

      // 设置密保问题
      Row() {
        Blank()
        Text('设置密保问题')
          .fontSize(14)
          .fontColor('rgba(161, 98, 69, 0.8)')
          .fontWeight(FontWeight.Medium)
          .onClick(() => {
            console.log('设置密保问题')
          })
      }
      .width('100%')
      .margin({ top: 4 })

      // 注册按钮
      Button(this.viewModel.isLoading ? '处理中...' : '注册')
        .width('100%')
        .height(56)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor('#FFFFFF')
        .borderRadius(28)
        .enabled(!this.viewModel.isLoading)
        .backgroundColor(undefined)
        .linearGradient({
          angle: 135,
          colors: this.viewModel.isLoading ? [
            ['rgba(255, 81, 0, 0.5)', 0.0],
            ['rgba(255, 81, 0, 0.5)', 1.0]
          ] : [
            ['#FF6B35', 0.0],
            ['#FF5100', 0.5],
            ['#E64A00', 1.0]
          ]
        })
        .shadow(this.viewModel.isLoading ? undefined : {
          radius: 20,
          color: 'rgba(255, 81, 0, 0.35)',
          offsetY: 6
        })
        .stateEffect(true)
        .onClick(() => {
          this.viewModel.handleRegister()
        })
        .margin({ top: 12 })
    }
    .padding({ left: 20, right: 20, top: 8, bottom: 20 })
  }

  @Builder
  PremiumInputField(
    label: string,
    placeholder: string,
    value: string,
    onChange: (value: string) => void
  ) {
    Column({ space: 8 }) {
      Text(label)
        .fontSize(15)
        .fontColor('#1D110C')
        .fontWeight(FontWeight.Medium)

      Row({ space: 12 }) {
        Text('👤')
          .fontSize(20)

        TextInput({ placeholder: placeholder, text: value })
          .fontSize(16)
          .fontColor('#1D110C')
          .fontWeight(FontWeight.Medium)
          .placeholderColor('rgba(161, 98, 69, 0.4)')
          .backgroundColor(Color.Transparent)
          .border({ width: 0 })
          .layoutWeight(1)
          .onChange(onChange)
          .caretColor('#FF5100')
      }
      .width('100%')
      .height(54)
      .padding({ left: 16, right: 16 })
      .borderRadius(12)
      .backgroundColor('#FFF9F6')
      .border({
        width: value.length > 0 ? 2 : 1,
        color: value.length > 0 ? 'rgba(255, 81, 0, 0.5)' : '#EAD6CD'
      })
      .animation({ duration: 200 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  PremiumPasswordField() {
    Column({ space: 8 }) {
      Text('密码')
        .fontSize(15)
        .fontColor('#1D110C')
        .fontWeight(FontWeight.Medium)

      Row({ space: 0 }) {
        Row({ space: 12 }) {
          Text('🔒')
            .fontSize(18)

          TextInput({
            placeholder: '请输入密码',
            text: this.viewModel.accountPwd
          })
            .type(this.viewModel.isPasswordVisible ? InputType.Normal : InputType.Password)
            .fontSize(16)
            .fontColor('#1D110C')
            .fontWeight(FontWeight.Medium)
            .placeholderColor('rgba(161, 98, 69, 0.4)')
            .backgroundColor(Color.Transparent)
            .border({ width: 0 })
            .layoutWeight(1)
            .onChange((value: string) => {
              this.viewModel.accountPwd = value
            })
            .caretColor('#FF5100')
        }
        .layoutWeight(1)
        .padding({ left: 16, right: 12 })
        .height(54)

        Row() {
          Text(this.viewModel.isPasswordVisible ? '👁' : '👁‍🗨')
            .fontSize(18)
        }
        .width(54)
        .height(54)
        .justifyContent(FlexAlign.Center)
        .onClick(() => {
          this.viewModel.togglePasswordVisibility()
        })
        .backgroundColor('rgba(255, 81, 0, 0.05)')
        .borderRadius({ topRight: 12, bottomRight: 12 })
      }
      .width('100%')
      .height(54)
      .borderRadius(12)
      .backgroundColor('#FFF9F6')
      .border({
        width: this.viewModel.accountPwd.length > 0 ? 2 : 1,
        color: this.viewModel.accountPwd.length > 0 ? 'rgba(255, 81, 0, 0.5)' : '#EAD6CD'
      })
      .clip(true)
      .animation({ duration: 200 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
