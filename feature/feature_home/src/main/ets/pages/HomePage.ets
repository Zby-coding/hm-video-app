/**
 * 首页 - 短视频流
 * 参考文档: https://developer.huawei.com/consumer/cn/doc/best-practices/bpta-avplayer-short-video
 * - Swiper + LazyForEach + cachedCount实现懒加载
 * - 预加载下一视频到prepared状态
 * - onAnimationStart更新索引实现预接力
 */
import { getAxiosUtil, VideoCategoryId } from 'common';
import { VideoPlayer } from '../views/VideoPlayer';

// 视频API响应数据接口
interface VideoApiResponseData {
  link?: string;
  url?: string;
  title?: string;
  cover?: string;
}

// 通用API响应接口
interface IApiResponse<T = VideoApiResponseData | string> {
  code: number;
  data: T;
  message: string;
  timestamp: number;
}

// 视频数据模型
@ObservedV2
class VideoData {
  @Trace id: string;
  @Trace url: string | undefined;
  @Trace categoryId: VideoCategoryId;
  @Trace isPrepared: boolean = false;
  @Trace isLoading: boolean = false;

  constructor(id: string, categoryId: VideoCategoryId) {
    this.id = id;
    this.categoryId = categoryId;
    this.url = undefined;
  }
}

// Tab配置
interface TabConfig {
  id: VideoCategoryId;
  name: string;
}

const TABS: TabConfig[] = [
  { id: VideoCategoryId.GAO_ZHI_LIANG, name: '高质量' },
  { id: VideoCategoryId.HAN_FU, name: '汉服' },
  { id: VideoCategoryId.TIAN_MEI, name: '甜美' },
  { id: VideoCategoryId.JK, name: 'JK' },
  { id: VideoCategoryId.BAI_SI, name: '白丝' }
];

// 视频数据源
class VideoDataSource implements IDataSource {
  private videos: VideoData[] = [];
  private listeners: DataChangeListener[] = [];

  constructor(videos: VideoData[]) {
    this.videos = videos;
  }

  totalCount(): number {
    return this.videos.length;
  }

  getData(index: number): VideoData {
    return this.videos[index];
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    if (this.listeners.indexOf(listener) < 0) {
      this.listeners.push(listener);
    }
  }

  unregisterDataChangeListener(listener: DataChangeListener): void {
    const index = this.listeners.indexOf(listener);
    if (index >= 0) {
      this.listeners.splice(index, 1);
    }
  }

  // 更新视频URL
  updateVideoUrl(index: number, url: string): void {
    if (index >= 0 && index < this.videos.length) {
      console.info('[VideoDataSource] updateVideoUrl index:', index, 'oldUrl:', this.videos[index].url, 'newUrl:', url);
      this.videos[index].url = url;
      this.videos[index].isPrepared = true;
      console.info('[VideoDataSource] Calling notifyDataReload');
      this.notifyDataReload();
    }
  }

  private notifyDataReload(): void {
    this.listeners.forEach(listener => {
      listener.onDataReloaded();
    });
  }
}

@ComponentV2
export struct HomePage {
  @Local currentTab: number = 0;
  @Local currentIndex: number = 0;
  @Local dataSources: VideoDataSource[] = [];

  // 监听currentIndex变化
  @Monitor('currentIndex')
  onCurrentIndexChange(): void {
    console.info('[HomePage] Current index changed:', this.currentIndex);
    // 预加载当前索引前后的视频
    this.preloadVideos(this.currentTab);
  }

  aboutToAppear(): void {
    // 初始化每个Tab的数据源，使用对应的categoryId
    this.dataSources = TABS.map((tab: TabConfig) => {
      const videos: VideoData[] = [];
      // 创建无限循环的视频数据
      for (let i = 0; i < 100; i++) {
        videos.push(new VideoData(`video_${i}`, tab.id));
      }
      return new VideoDataSource(videos);
    });

    // 加载前几个视频的数据
    this.preloadVideos(0);
  }

  async preloadVideos(tabIndex: number): Promise<void> {
    const dataSource = this.dataSources[tabIndex];
    if (!dataSource) return;

    // 预加载：当前、前一个、后一个
    const indicesToLoad = [
      this.currentIndex,
      this.currentIndex - 1,
      this.currentIndex + 1
    ];

    // 串行加载，避免并发冲突
    for (const index of indicesToLoad) {
      if (index >= 0 && index < dataSource.totalCount()) {
        const video = dataSource.getData(index);
        if (!video.url && !video.isLoading) {
          await this.fetchVideoUrl(tabIndex, index);
        }
      }
    }
  }

  async fetchVideoUrl(tabIndex: number, videoIndex: number): Promise<void> {
    const dataSource = this.dataSources[tabIndex];
    if (!dataSource) return;

    const video = dataSource.getData(videoIndex);
    if (!video) return;
    const categoryId = TABS[tabIndex].id;

    try {
      video.isLoading = true;
      const axiosUtil = getAxiosUtil();
      if (!axiosUtil) return;

      const params: Record<string, string> = {
        "type": "json",
        "id": categoryId
      };

      console.info(`[HomePage] Fetching video: tab=${tabIndex}, index=${videoIndex}, category=${categoryId}`);

      const response: IApiResponse = await axiosUtil.get('ksvideo', params);

      let videoUrl = '';
      const data = response.data;

      // 使用类型守卫检查数据格式
      if (typeof data === 'object' && data !== null) {
        const videoData = data as VideoApiResponseData;
        if (videoData.link && typeof videoData.link === 'string') {
          videoUrl = videoData.link;
        } else if (videoData.url && typeof videoData.url === 'string') {
          videoUrl = videoData.url;
        }
      } else if (typeof data === 'string') {
        videoUrl = data;
      }

      if (videoUrl) {
        dataSource.updateVideoUrl(videoIndex, videoUrl);
        console.info(`[HomePage] Video loaded: tab=${tabIndex}, index=${videoIndex}`);
      }
    } catch (error) {
      const err = error instanceof Error ? error : new Error(String(error));
      console.error(`[HomePage] Fetch error: tab=${tabIndex}, index=${videoIndex}`, err.message);
    } finally {
      video.isLoading = false;
    }
  }

  build() {
    Column() {
      // 顶部Tab栏
      Tabs({ index: $$this.currentTab }) {
        ForEach(TABS, (tab: TabConfig, index: number) => {
          TabContent() {
            this.buildVideoFlow(index)
          }
          .tabBar(this.buildTabBarItem(tab.name, index === this.currentTab))
        }, (tab: TabConfig) => tab.id)
      }
      .width('100%')
      .layoutWeight('1')
      .barMode(BarMode.Scrollable)
      .barHeight(48)
      .barBackgroundColor('#1A1A1A')
      .animationDuration(300)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#000')
  }

  @Builder
  buildTabBarItem(name: string, isSelected: boolean) {
    Text(name)
      .fontSize(15)
      .fontColor(isSelected ? '#007DFF' : '#999')
      .fontWeight(isSelected ? FontWeight.Bold : FontWeight.Normal)
      .padding({ left: 16, right: 16, top: 8, bottom: 8 })
  }

  @Builder
  buildVideoFlow(tabIndex: number) {
    if (!this.dataSources[tabIndex]) {
      Column() {
        Text('加载中...')
          .fontSize(16)
          .fontColor('#999')
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
    } else {
      Swiper() {
      LazyForEach(this.dataSources[tabIndex], (video: VideoData, index: number) => {
        if (!video) {
          Column() { Text('数据错误') }
            .width('100%').height('100%').justifyContent(FlexAlign.Center)
        } else {
          VideoPlayer({
            videoUrl: video.url ?? '',
            isActive: index === this.currentIndex
          })
        }
      }, (video: VideoData) => video.id)
    }
    .width('100%')
    .height('100%')
    .vertical(true) // 垂直滑动
    .loop(false)
    .indicator(false)
    .duration(300) // 转场动画300ms
    .curve(Curve.Ease) // 使用Ease曲线
    .cachedCount(3) // 缓存池大小：当前+前后各1
    .index($$this.currentIndex)
    .onChange((index: number) => {
      // 注意：索引更新在onAnimationStart中进行预接力
      console.info('[HomePage] Swiper onChange:', index);
    })
    .onAnimationStart((index: number) => {
      // 动画开始时更新索引，实现预接力
      console.info('[HomePage] Animation start, index:', index);
      this.currentIndex = index;
      // 预加载新索引前后的视频
      this.preloadVideos(tabIndex);
    })
    }
  }
}
