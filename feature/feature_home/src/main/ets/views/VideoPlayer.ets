/**
 * 视频播放器组件 - 基于AVPlayer + XComponent
 * 参考文档: https://developer.huawei.com/consumer/cn/doc/best-practices/bpta-avplayer-short-video
 */
import { media } from '@kit.MediaKit';
import { BusinessError } from '@kit.BasicServicesKit';

// 倍速选项
interface SpeedOption {
  label: string;
  value: media.PlaybackSpeed;
}

@ComponentV2
export struct VideoPlayer {
  @Param videoUrl: string = '';
  @Param isActive: boolean = false;
  @Local isLoading: boolean = true;
  @Local hasError: boolean = false;
  @Local isPlaying: boolean = false;
  @Local isPrepared: boolean = false;
  @Local xComponentId: string = '';
  @Local showControls: boolean = false;
  @Local currentSpeed: media.PlaybackSpeed = media.PlaybackSpeed.SPEED_FORWARD_1_00_X;
  @Local currentVolume: number = 1.0;
  @Local showSpeedPanel: boolean = false;
  @Local showVolumePanel: boolean = false;
  @Local bufferingProgress: number = 0;
  @Local currentTime: number = 0;
  @Local duration: number = 0;
  @Local isDraggingProgress: boolean = false;
  private avPlayer: media.AVPlayer | null = null;
  private surfaceId: string = '';
  private xComponentController: XComponentController = new XComponentController();
  private controlsTimer: number = -1;

  // 倍速选项
  private readonly SPEED_OPTIONS: SpeedOption[] = [
    { label: '0.5x', value: media.PlaybackSpeed.SPEED_FORWARD_0_50_X },
    { label: '0.75x', value: media.PlaybackSpeed.SPEED_FORWARD_0_75_X },
    { label: '正常', value: media.PlaybackSpeed.SPEED_FORWARD_1_00_X },
    { label: '1.25x', value: media.PlaybackSpeed.SPEED_FORWARD_1_25_X },
    { label: '1.5x', value: media.PlaybackSpeed.SPEED_FORWARD_1_50_X },
    { label: '2.0x', value: media.PlaybackSpeed.SPEED_FORWARD_2_00_X }
  ];

  // 监听videoUrl变化
  @Monitor('videoUrl')
  onVideoUrlChange(): void {
    console.info('[VideoPlayer] @Monitor videoUrl changed - URL:', this.videoUrl?.substring(0, 50) || 'EMPTY', 'surfaceId:', !!this.surfaceId);
    if (this.videoUrl) {
      if (this.surfaceId) {
        this.prepareVideo();
      } else {
        console.info('[VideoPlayer] URL ready, waiting for surfaceId');
      }
    }
  }

  // 监听isActive变化
  @Monitor('isActive')
  onActiveChange(): void {
    console.info('[VideoPlayer] Active changed:', this.isActive);
    if (this.isActive && this.isPrepared) {
      this.play();
    } else if (!this.isActive && this.isPlaying) {
      this.pause();
    }
  }

  aboutToAppear(): void {
    this.xComponentId = `VideoPlayer_${Date.now()}_${Math.random()}`;
    console.info('[VideoPlayer] aboutToAppear - id:', this.xComponentId, 'videoUrl:', this.videoUrl?.substring(0, 50) || 'EMPTY');
  }

  aboutToRecycle(): void {
    this.releasePlayer();
    this.clearControlsTimer();
  }

  // 显示控制面板并设置自动隐藏
  private showControlsPanel(): void {
    this.showControls = true;
    this.resetControlsTimer();
  }

  // 隐藏控制面板
  private hideControlsPanel(): void {
    this.showControls = false;
    this.showSpeedPanel = false;
    this.showVolumePanel = false;
  }

  // 重置自动隐藏计时器
  private resetControlsTimer(): void {
    this.clearControlsTimer();
    this.controlsTimer = setTimeout(() => {
      this.hideControlsPanel();
    }, 3000);
  }

  // 清除计时器
  private clearControlsTimer(): void {
    if (this.controlsTimer !== -1) {
      clearTimeout(this.controlsTimer);
      this.controlsTimer = -1;
    }
  }

  // 切换播放/暂停
  private togglePlay(): void {
    if (this.isPlaying) {
      this.pause();
    } else {
      this.play();
    }
    this.resetControlsTimer();
  }

  // 设置倍速
  private setSpeed(speed: media.PlaybackSpeed): void {
    if (this.avPlayer && this.isPrepared) {
      this.avPlayer.setSpeed(speed);
      this.currentSpeed = speed;
      console.info('[VideoPlayer] Speed set to:', speed);
    }
    this.showSpeedPanel = false;
  }

  // 设置音量
  private setVolume(volume: number): void {
    if (this.avPlayer && this.isPrepared) {
      this.avPlayer.setVolume(volume);
      this.currentVolume = volume;
      console.info('[VideoPlayer] Volume set to:', volume);
    }
  }

  // 跳转到指定位置
  async seekTo(time: number): Promise<void> {
    if (this.avPlayer && this.isPrepared) {
      try {
        await this.avPlayer.seek(time);
        this.currentTime = time;
        console.info('[VideoPlayer] Seek to:', time);
      } catch (error) {
        this.handleError('Seek error', error);
      }
    }
  }

  // 格式化时间显示 (秒 -> MM:SS)
  private formatTime(seconds: number): string {
    if (!isFinite(seconds) || seconds < 0) {
      return '00:00';
    }
    const mins = Math.floor(seconds / 60);
    const secs = Math.floor(seconds % 60);
    return `${mins.toString().padStart(2, '0')}:${secs.toString().padStart(2, '0')}`;
  }

  async prepareVideo(): Promise<void> {
    console.info('[VideoPlayer] prepareVideo called - URL:', this.videoUrl?.substring(0, 50) || 'EMPTY', 'surfaceId:', this.surfaceId ? 'SET' : 'EMPTY');
    if (!this.videoUrl || !this.surfaceId) {
      console.warn('[VideoPlayer] prepareVideo early return - URL:', !!this.videoUrl, 'surfaceId:', !!this.surfaceId);
      return;
    }

    try {
      // 如果已有播放器，先释放
      if (this.avPlayer) {
        await this.releasePlayer();
      }

      // 步骤1: 创建AVPlayer实例 → idle状态
      this.avPlayer = await media.createAVPlayer();
      console.info('[VideoPlayer] AVPlayer created, state: idle');

      // 步骤2: 设置事件监听（包括stateChange）
      this.setupEventListeners();

      // 步骤3: 设置播放资源 → 触发initialized状态
      this.avPlayer.url = this.videoUrl;
      console.info('[VideoPlayer] URL set, waiting for stateChange callback');

      // 注意：后续流程在stateChange的initialized回调中处理

    } catch (error) {
      this.handleError('Prepare error', error);
    }
  }

  setupEventListeners(): void {
    if (!this.avPlayer) {
      return;
    }

    // 状态变化监听 - 官方模式：在回调中处理后续流程
    const stateChangeFn: Function = (state: string, reason: string): void => {
      console.info('[VideoPlayer] State:', state, 'Reason:', reason);
      switch (state) {
        case 'idle':
          this.isPlaying = false;
          this.isPrepared = false;
          break;

        case 'initialized':
          // 官方模式：在此处设置surfaceId并调用prepare()
          console.info('[VideoPlayer] Initialized, setting surfaceId and preparing');
          this.isPlaying = false;
          this.isPrepared = false;
          this.avPlayer!.surfaceId = this.surfaceId;
          this.avPlayer!.prepare().then(() => {
            console.info('[VideoPlayer] Prepare succeeded');
          }, (err: BusinessError) => {
            this.handleError('Prepare async error', err);
          });
          break;

        case 'prepared':
          // 准备完成，如果当前激活则播放
          console.info('[VideoPlayer] Prepared');
          this.isPrepared = true;
          this.isPlaying = false;
          this.isLoading = false;
          if (this.isActive) {
            this.play();
          }
          break;

        case 'playing':
          console.info('[VideoPlayer] Playing');
          this.isPlaying = true;
          this.isPrepared = true;
          break;

        case 'paused':
          console.info('[VideoPlayer] Paused');
          this.isPlaying = false;
          break;

        case 'completed':
          console.info('[VideoPlayer] Completed');
          this.isPlaying = false;
          break;

        case 'stopped':
          console.info('[VideoPlayer] Stopped');
          this.isPlaying = false;
          break;

        case 'released':
          console.info('[VideoPlayer] Released');
          this.isPlaying = false;
          this.isPrepared = false;
          break;

        default:
          console.warn('[VideoPlayer] Unknown state:', state);
      }
    };
    (this.avPlayer.on as Function)('stateChange', stateChangeFn);

    this.setupOtherEventListeners();
  }

  // 其他事件监听器
  private setupOtherEventListeners(): void {
    if (!this.avPlayer) {
      return;
    }

    this.avPlayer.on('durationUpdate', (duration: number) => {
      console.info('[VideoPlayer] Duration:', duration);
      this.duration = duration;
    });

    this.avPlayer.on('timeUpdate', (time: number) => {
      if (!this.isDraggingProgress) {
        this.currentTime = time;
      }
    });

    this.avPlayer.on('error', (err: BusinessError) => {
      console.error('[VideoPlayer] Error event:', JSON.stringify(err));
      this.hasError = true;
      this.isLoading = false;
      this.isPrepared = false;
      this.isPlaying = false;
    });

    // 缓冲更新监听 - 官方API签名: (infoType: media.BufferingInfoType, value: number)
    const bufferingUpdateFn: Function = (infoType: string, value: number): void => {
      console.info('[VideoPlayer] BufferingUpdate - infoType:', infoType, 'value:', value);
      // infoType: 'bufferingStart' | 'bufferingEnd' | 'bufferingUpdate'
      // value: 缓冲百分比 (0-100)
      if (infoType === 'bufferingUpdate') {
        this.bufferingProgress = value;
      } else if (infoType === 'bufferingStart') {
        this.isLoading = true;
      } else if (infoType === 'bufferingEnd') {
        this.isLoading = false;
      }
    };
    (this.avPlayer.on as Function)('bufferingUpdate', bufferingUpdateFn);

    // 倍速变化监听
    const speedChangeFn: Function = (speed: media.PlaybackSpeed): void => {
      console.info('[VideoPlayer] Speed changed:', speed);
      this.currentSpeed = speed;
    };
    (this.avPlayer.on as Function)('speedChange', speedChangeFn);

    // 音量变化监听
    const volumeChangeFn: Function = (volume: number): void => {
      console.info('[VideoPlayer] Volume changed:', volume);
      this.currentVolume = volume;
    };
    (this.avPlayer.on as Function)('volumeChange', volumeChangeFn);

    this.avPlayer.on('videoSizeChange', (width: number, height: number) => {
      console.info('[VideoPlayer] Video size:', width.toString(), 'x', height.toString());
    });
  }

  /**
   * 统一错误处理
   */
  private handleError(context: string, error: Object): void {
    let errorMessage = 'Unknown error';
    if (error instanceof Error) {
      errorMessage = error.message;
    } else if (typeof error === 'string') {
      errorMessage = error as string;
    } else if (error) {
      // 使用类型断言访问属性
      const errObj = error as BusinessError;
      if (errObj.message) {
        errorMessage = errObj.message;
      }
    }

    console.error(`[VideoPlayer] ${context}:`, errorMessage);

    // 检查是否有code属性（BusinessError）
    if (error) {
      const errObj = error as BusinessError;
      if (errObj.code) {
        console.error(`[VideoPlayer] ${context} code:`, errObj.code);
      }
    }

    this.hasError = true;
    this.isLoading = false;
    this.isPrepared = false;
  }

  async play(): Promise<void> {
    if (this.avPlayer && this.isPrepared) {
      try {
        await this.avPlayer.play();
        console.info('[VideoPlayer] Play called');
      } catch (error) {
        this.handleError('Play error', error);
      }
    }
  }

  async pause(): Promise<void> {
    if (this.avPlayer) {
      try {
        await this.avPlayer.pause();
        console.info('[VideoPlayer] Pause called');
      } catch (error) {
        this.handleError('Pause error', error);
      }
    }
  }

  async reset(): Promise<void> {
    if (this.avPlayer) {
      try {
        await this.avPlayer.reset();
        this.isPlaying = false;
        this.isPrepared = false;
        console.info('[VideoPlayer] Reset called, state: idle');
      } catch (error) {
        this.handleError('Reset error', error);
      }
    }
  }

  async releasePlayer(): Promise<void> {
    try {
      if (this.avPlayer) {
        // Remove event listeners to prevent memory leaks
        this.avPlayer.off('stateChange');
        this.avPlayer.off('durationUpdate');
        this.avPlayer.off('timeUpdate');
        this.avPlayer.off('error');
        this.avPlayer.off('bufferingUpdate');
        this.avPlayer.off('videoSizeChange');
        (this.avPlayer.off as Function)('speedChange');
        (this.avPlayer.off as Function)('volumeChange');

        await this.avPlayer.release();
        this.avPlayer = null;
        console.info('[VideoPlayer] Player released');
      }
    } catch (error) {
      this.handleError('Release error', error);
    }
    this.isPlaying = false;
    this.isPrepared = false;
    this.currentTime = 0;
    this.duration = 0;
    this.isDraggingProgress = false;
  }

  build() {
    Stack() {
      XComponent({
        id: this.xComponentId,
        type: 'surface',
        controller: this.xComponentController
      })
        .onLoad(() => {
          console.info('[VideoPlayer] XComponent onLoad triggered');
          this.surfaceId = this.xComponentController.getXComponentSurfaceId();
          console.info('[VideoPlayer] SurfaceId obtained:', this.surfaceId);
          if (this.surfaceId) {
            if (this.videoUrl) {
              console.info('[VideoPlayer] Both ready, calling prepareVideo');
              this.prepareVideo();
            } else {
              console.info('[VideoPlayer] SurfaceId ready, waiting for URL');
            }
          } else {
            console.error('[VideoPlayer] XComponent onLoad - surfaceId is empty');
          }
        })
        .onDestroy(() => {
          console.info('[VideoPlayer] XComponent destroyed');
          this.releasePlayer();
        })
        .width('100%')
        .height('100%')
        .onClick(() => {
          this.showControlsPanel();
        })

      // 加载指示器
      if (this.isLoading) {
        Column() {
          LoadingProgress()
            .width(40)
            .height(40)
            .color('#FFF')
          Text('加载中...')
            .fontSize(12)
            .fontColor('#FFF')
            .margin({ top: 8 })
          if (this.bufferingProgress > 0 && this.bufferingProgress < 100) {
            Text(`${this.bufferingProgress}%`)
              .fontSize(12)
              .fontColor('#FFF')
              .margin({ top: 4 })
          }
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor('rgba(0,0,0,0.4)')
      }

      // 错误提示
      if (this.hasError) {
        Column() {
          Text('播放失败')
            .fontSize(14)
            .fontColor('#FFF')
            .margin({ bottom: 12 })
          Button('重试')
            .fontSize(12)
            .backgroundColor('#007DFF')
            .onClick(() => {
              this.hasError = false;
              this.prepareVideo();
            })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor('rgba(0,0,0,0.6)')
      }

      // 控制面板
      if (this.showControls && !this.hasError && !this.isLoading) {
        this.buildControlsPanel()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#000')
  }

  @Builder
  buildControlsPanel() {
    Stack() {
      // 透明背景层，点击时隐藏控制面板
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('transparent')
        .onClick(() => {
          this.hideControlsPanel();
        })

      Column() {
        Blank()
          .layoutWeight(1)

        // 底部控制区域
        Column() {
          // 进度条 + 时间显示
          Row() {
            Text(this.formatTime(this.currentTime))
              .fontSize(12)
              .fontColor('#FFF')
              .width(50)

            Slider({
              value: this.isDraggingProgress ? this.currentTime : this.currentTime,
              min: 0,
              max: this.duration > 0 ? this.duration : 1,
              step: 1000,
              style: SliderStyle.OutSet
            })
              .blockColor('#FFF')
              .trackColor('rgba(255,255,255,0.3)')
              .selectedColor('#007DFF')
              .layoutWeight(1)
              .margin({ left: 8, right: 8 })
              .onChange((value: number) => {
                this.currentTime = value;
              })
              .onTouch((event: TouchEvent) => {
                if (event.type === TouchType.Down) {
                  this.isDraggingProgress = true;
                } else if (event.type === TouchType.Up) {
                  this.isDraggingProgress = false;
                  this.seekTo(this.currentTime);
                }
                this.resetControlsTimer();
              })

            Text(this.formatTime(this.duration))
              .fontSize(12)
              .fontColor('#FFF')
              .width(50)
              .textAlign(TextAlign.End)
          }
          .width('100%')
          .height(40)
          .alignItems(VerticalAlign.Center)

          // 播放控制 + 倍速 + 音量
          Row() {
            // 播放/暂停按钮
            Button() {
              Text(this.isPlaying ? '⏸' : '▶')
                .fontSize(16)
            }
            .width(40)
            .height(40)
            .backgroundColor('rgba(0,0,0,0.5)')
            .borderRadius(20)
            .type(ButtonType.Normal)
            .onClick(() => {
              this.togglePlay();
            })

            Blank()
              .layoutWeight(1)

            // 倍速按钮
            Button(this.getSpeedLabel(this.currentSpeed))
              .fontSize(12)
              .fontColor('#FFF')
              .backgroundColor('rgba(0,0,0,0.6)')
              .borderRadius(16)
              .padding({ left: 8, right: 8, top: 4, bottom: 4 })
              .margin({ right: 8 })
              .onClick(() => {
                this.showSpeedPanel = !this.showSpeedPanel;
                this.showVolumePanel = false;
                this.resetControlsTimer();
              })

            // 音量按钮
            Button() {
              Row() {
                Text('🔊')
                  .fontSize(14)
                Text(`${Math.round(this.currentVolume * 100)}%`)
                  .fontSize(11)
                  .fontColor('#FFF')
                  .margin({ left: 4 })
              }
            }
            .fontSize(12)
            .fontColor('#FFF')
            .backgroundColor('rgba(0,0,0,0.6)')
            .borderRadius(16)
            .padding({ left: 8, right: 8, top: 4, bottom: 4 })
            .onClick(() => {
              this.showVolumePanel = !this.showVolumePanel;
              this.showSpeedPanel = false;
              this.resetControlsTimer();
            })
          }
          .width('100%')
          .height(50)
          .padding({ left: 16, right: 16 })
        }
        .padding({ bottom: 20, left: 16, right: 16 })
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')
      .height('100%')

      // 倍速选择面板（浮动）
      if (this.showSpeedPanel) {
        Column() {
          ForEach(this.SPEED_OPTIONS, (option: SpeedOption) => {
            Text(option.label)
              .fontSize(14)
              .fontColor(option.value === this.currentSpeed ? '#007DFF' : '#FFF')
              .width('100%')
              .height(40)
              .textAlign(TextAlign.Center)
              .onClick(() => {
                this.setSpeed(option.value);
                this.resetControlsTimer();
              })
          })
        }
        .width(80)
        .backgroundColor('rgba(0,0,0,0.9)')
        .borderRadius(8)
        .position({ x: '70%', y: '75%' })
        .translate({ x: '-50%', y: '-50%' })
        .shadow({ radius: 10, color: 'rgba(0,0,0,0.5)' })
      }

      // 音量控制面板（浮动）
      if (this.showVolumePanel) {
        Column() {
          Row() {
            Text('🔈')
              .fontSize(14)

            Slider({
              value: this.currentVolume,
              min: 0,
              max: 1,
              step: 0.05,
              style: SliderStyle.OutSet
            })
              .blockColor('#FFF')
              .trackColor('#666')
              .selectedColor('#007DFF')
              .width(100)
              .layoutWeight(1)
              .margin({ left: 8, right: 8 })
              .onChange((value: number) => {
                this.setVolume(value);
              })

            Text('🔊')
              .fontSize(14)
          }
          .width('100%')
          .padding({ left: 12, right: 12 })
        }
        .width(150)
        .height(60)
        .backgroundColor('rgba(0,0,0,0.9)')
        .borderRadius(8)
        .position({ x: '70%', y: '75%' })
        .translate({ x: '-50%', y: '-50%' })
        .shadow({ radius: 10, color: 'rgba(0,0,0,0.5)' })
        .onClick(() => {
          // 阻止点击穿透
        })
      }
    }
    .width('100%')
    .height('100%')
  }

  // 获取倍速标签
  private getSpeedLabel(speed: media.PlaybackSpeed): string {
    const option = this.SPEED_OPTIONS.find(opt => opt.value === speed);
    return option ? option.label : '1.0x';
  }
}
