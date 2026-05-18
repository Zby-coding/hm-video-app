/**
 * 分类 - 分类浏览组件
 */
@ComponentV2
export struct CategoryPage {
  build() {
    Column() {
      // 顶部标题
      Text('分类')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor('#1D110C')
        .width('100%')
        .padding({ left: 20, right: 20, top: 16, bottom: 16 })

      // 分类网格
      Grid() {
        ForEach(['美食', '旅行', '运动', '音乐', '电影', '阅读', '游戏', '摄影', '时尚', '科技', '汽车', '宠物'],
          (category: string, index: number) => {
            GridItem() {
              Column({ space: 8 }) {
                Text('📁')
                  .fontSize(32)
                Text(category)
                  .fontSize(14)
                  .fontColor('#333')
              }
              .width('100%')
              .height(100)
              .backgroundColor('#FFFFFF')
              .borderRadius(8)
              .justifyContent(FlexAlign.Center)
            }
          })
      }
      .columnsTemplate('1fr 1fr 1fr')
      .rowsGap(12)
      .columnsGap(12)
      .width('100%')
      .layoutWeight(1)
      .padding({ left: 16, right: 16, bottom: 16 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFF9F6')
  }
}
