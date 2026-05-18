import { promptAction } from '@kit.ArkUI';
import { getAxiosUtil, VideoCategoryId } from 'common';

interface IVideoData {
  url?: string;
  link?: string;
  title?: string;
  cover?: string;
}

interface IApiResponse {
  code: number;
  data: IVideoData | string;
  message: string;
  timestamp: number;
}

@ObservedV2
export class HomeViewModel {
  @Trace content: string = '加载中...';
  @Trace isLoading: boolean = true;
  @Trace errorMessage: string = '';
  @Trace currentCategory: string = 'GaoZhiLiangXiaoJieJie';

  async loadData(categoryId: VideoCategoryId = VideoCategoryId.GAO_ZHI_LIANG): Promise<void> {
    try {
      const axiosUtil = getAxiosUtil();
      if (!axiosUtil) {
        this.errorMessage = 'AxiosUtil 未初始化';
        this.isLoading = false;
        return;
      }

      const params: Record<string, string> = {
        "type": "json",
        "id": categoryId
      };
      const response: IApiResponse = await axiosUtil.get('ksvideo', params);

      console.info('[HomeViewModel] Category:', categoryId);
      console.info('[HomeViewModel] API Response:', JSON.stringify(response));

      let videoUrl = '';
      if (typeof response.data === 'string') {
        videoUrl = response.data;
      } else if (typeof response.data === 'object' && response.data !== null) {
        videoUrl = response.data.link || response.data.url || '';
      }
      this.content = videoUrl || JSON.stringify(response.data);
      this.currentCategory = categoryId;
      this.isLoading = false;

      promptAction.showToast({
        message: '数据加载成功',
        duration: 2000
      });
    } catch (error) {
      const err = error as Error;
      console.error('[HomeViewModel] Load error:', JSON.stringify(err));
      this.errorMessage = `加载失败: ${err.message}`;
      this.isLoading = false;

      promptAction.showToast({
        message: '加载失败',
        duration: 2000
      });
    }
  }

  switchCategory(categoryId: VideoCategoryId): void {
    this.isLoading = true;
    this.errorMessage = '';
    this.loadData(categoryId);
  }
}
