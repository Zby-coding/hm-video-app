import axios, {
  AxiosError,
  FormData as AxiosFormData,
  AxiosHeaders,
  AxiosInstance,
  AxiosProgressEvent,
  AxiosRequestConfig,
  AxiosResponse,
  GenericAbortSignal,
  InternalAxiosRequestConfig
} from '@ohos/axios';
import { preferences } from '@kit.ArkData';
import { Context } from '@kit.AbilityKit';
import { HMRouterMgr } from '@hadss/hmrouter';

/**
 * 请求数据类型 - 支持对象、字符串和数组
 */
export type RequestData = Record<string, string | number | boolean | null> | string | number[];

/**
 * 响应数据类型 - 默认支持对象
 */
export type ResponseData = Record<string, string | number | boolean | null>;

/**
 * 请求配置扩展接口
 */
export interface RequestConfig {
  url?: string;
  method?: string;
  params?: Record<string, string | number | boolean>;
  data?: RequestData;
  headers?: AxiosHeaders;
  timeout?: number;
  skipLoading?: boolean;
  skipAuth?: boolean;
  retryCount?: number;
  signal?: GenericAbortSignal;
}

/**
 * 响应数据接口
 */
export interface ApiResponse<T = ResponseData> {
  code: number;
  data: T;
  message: string;
  timestamp: number;
}


/**
 * 视频分类枚举
 * 对应 ksvideo API 的 id 参数
 * API 文档: https://api.mmp.cc/doc/ksvideo.html
 * 示例: https://api.mmp.cc/api/ksvideo?type=mp4&id=jk
 */
export enum VideoCategoryId {
  JK = 'jk',
  YU_MENG = 'YuMeng',
  NV_DA = 'NvDa',
  BAI_SI = 'BaiSi',
  TIAN_MEI = 'TianMei',
  LUO_LI = 'LuoLi',
  BIAN_ZHUANG = 'BianZhuang',
  HEI_SI = 'HeiSi',
  GAO_ZHI_LIANG = 'GaoZhiLiangXiaoJieJie',
  HAN_FU = 'HanFu',
  CHUAN_DA = 'ChuanDa',
  SHE_JIE = 'SheJie',
  QING_CUN = 'QingCun',
  YU_ZU = 'YuZu',
  RE_WU = 'ReWu',
  NV_GAO = 'NvGao'
}

/**
 * 视频请求参数
 */
export interface IVideoRequestParams {
  type?: 'mp4' | 'json'; // 默认 'mp4'
  id: VideoCategoryId;
}

/**
 * 视频API响应接口
 */
export interface IVideoApiResponse {
  code: number;
  data: string; // 视频URL或JSON内容
  message: string;
}

/**
 * 视频数据接口
 */
export interface IVideoData {
  url?: string;
  title?: string;
  cover?: string;
}

/**
 * 视频请求参数类型别名 - 用于网络请求
 */
export type VideoRequestParamsType = Record<string, string | number | boolean>;

/**
 * 上传进度回调
 */
export type UploadProgressCallback = (progressEvent: AxiosProgressEvent) => void;

/**
 * 下载进度回调
 */
export type DownloadProgressCallback = (progressEvent: AxiosProgressEvent) => void;

/**
 * 加载状态回调
 */
export type LoadingCallback = (show: boolean) => void;

/**
 * HTTP 方法枚举
 */
export enum HttpMethod {
  GET = 'get',
  POST = 'post',
  PUT = 'put',
  DELETE = 'delete',
  PATCH = 'patch'
}

/**
 * 扩展配置接口 - 用于自定义属性
 */
interface ConfigExtensions {
  skipLoading?: boolean;
  skipAuth?: boolean;
  retryCount?: number;
}

/**
 * 扩展请求配置 - 继承并添加自定义属性
 */
interface ExtendedAxiosRequestConfig extends InternalAxiosRequestConfig, ConfigExtensions {}

/**
 * 请求队列项
 */
interface QueueItem {
  config: InternalAxiosRequestConfig;
  resolve: (value: AxiosResponse) => void;
  reject: (reason: Error) => void;
}

/**
 * 中止原因接口
 */
interface AbortReason {
  message?: string;
  code?: string | number;
}

/**
 * 中止状态接口
 */
interface AbortState {
  value: boolean;
  reason?: AbortReason;
}

/**
 * 取消控制器接口
 */
export interface IAbortController {
  signal: GenericAbortSignal;
  abort: (reason?: AbortReason) => void;
}

/**
 * 网络请求工具类
 * 提供完整的网络请求封装，包括拦截器、重试、队列、上传下载等功能
 */
export class AxiosUtil {
  private instance: AxiosInstance;
  private context: Context;
  private preferencesName: string = 'AxiosUtilPrefs';
  private tokenKey: string = 'auth_token';
  private maxConcurrent: number = 5;
  private requestQueue: QueueItem[] = [];
  private activeCount: number = 0;
  private activeRequests: Set<Promise<AxiosResponse>> = new Set();
  private loadingCallback: LoadingCallback | null = null;
  private maxRetry: number = 3;
  private retryDelay: number = 1000;

  constructor(context: Context, baseURL?: string) {
    this.context = context;
    this.instance = axios.create({
      baseURL: baseURL || 'https://api.mmp.cc/api/',
      timeout: 30000,
      headers: {
        'Content-Type': 'application/json'
      }
    });

    this.setupInterceptors();
  }


  /**
   * 获取重试次数配置
   */
  private getRetryCount(config: InternalAxiosRequestConfig): number {
    const extendedConfig = config as ExtendedAxiosRequestConfig;
    const value = extendedConfig.retryCount;
    return typeof value === 'number' ? value : 0;
  }

  /**
   * 设置跳过加载标志
   */
  private setSkipLoading(config: InternalAxiosRequestConfig, value: boolean): void {
    const extendedConfig = config as ExtendedAxiosRequestConfig;
    extendedConfig.skipLoading = value;
  }

  /**
   * 设置跳过认证标志
   */
  private setSkipAuth(config: InternalAxiosRequestConfig, value: boolean): void {
    const extendedConfig = config as ExtendedAxiosRequestConfig;
    extendedConfig.skipAuth = value;
  }

  /**
   * 设置重试次数
   */
  private setRetryCount(config: InternalAxiosRequestConfig, value: number): void {
    const extendedConfig = config as ExtendedAxiosRequestConfig;
    extendedConfig.retryCount = value;
  }

  /**
   * 设置拦截器
   */
  private setupInterceptors(): void {
    // 请求拦截器
    this.instance.interceptors.request.use(
      async (config: InternalAxiosRequestConfig): Promise<InternalAxiosRequestConfig> => {
        // 构建完整URL用于调试
        const baseURL = config.baseURL || this.instance.defaults.baseURL || '';
        const url = config.url || '';
        const params = config.params ? '?' + Object.keys(config.params)
          .map((key: string): string => `${encodeURIComponent(key)}=${encodeURIComponent(String(config.params![key]))}`)
          .join('&') : '';
        const fullUrl = baseURL + url + params;

        console.log(`[AxiosUtil] Request URL: ${fullUrl}`);
        console.log(`[AxiosUtil] Request method: ${config.method}`);
        console.log(`[AxiosUtil] Request params:`, JSON.stringify(config.params));

        const token = await this.getToken();
        if (token) {
          config.headers.Authorization = token;
        }
        return config;
      },
      (error: AxiosError): Promise<never> => {
        console.error(`[AxiosUtil] Request error: ${error.message}`);
        return Promise.reject(error);
      }
    );

    // 响应拦截器
    this.instance.interceptors.response.use(
      (response: AxiosResponse<ResponseData>): AxiosResponse => {
        console.log(`[AxiosUtil] Response status: ${response.status}`);
        console.log(`[AxiosUtil] Response data type: ${typeof response.data}`);
        console.log(`[AxiosUtil] Response data:`, JSON.stringify(response.data));

        const data = response.data;
        if (typeof data === 'object' && data !== null) {
          const respData = data as ResponseData;
          if (respData.code !== undefined) {
            const codeNum = Number(respData.code);
            if (codeNum === 200 || codeNum === 1) {
              console.info(`[AxiosUtil] Success: ${response.config.url}`, JSON.stringify(respData.message || ''));
              return response;
            } else if (codeNum === 400) {
              console.warn(`[AxiosUtil] Bad Request: ${response.config.url}`, JSON.stringify(respData.message || ''));
              return response;
            } else if (codeNum === 401) {
              console.warn(`[AxiosUtil] Unauthorized: ${response.config.url}`);
              this.clearToken();
              this.navigateToLogin();
              return response;
            }
          }
        }

        // 处理直接返回数据的响应 (如 ksvideo API 返回视频URL或JSON)
        console.info(`[AxiosUtil] Raw Response: ${response.status} ${response.config.url}`);
        return response;
      },
      async (error: AxiosError): Promise<never> => {
        this.handleError(error);
        return Promise.reject(error);
      }
    );
  }

  /**
   * 处理错误
   */
  private handleError(error: AxiosError): void {
    let message: string = '请求失败';

    if (error.response) {
      const status: number = error.response.status;
      switch (status) {
        case 400:
          message = '请求参数错误';
          break;
        case 401:
          message = '未授权，请登录';
          break;
        case 403:
          message = '拒绝访问';
          break;
        case 404:
          message = '请求资源不存在';
          break;
        case 408:
          message = '请求超时';
          break;
        case 429:
          message = '请求过于频繁';
          break;
        case 500:
          message = '服务器内部错误';
          break;
        case 502:
          message = '网关错误';
          break;
        case 503:
          message = '服务不可用';
          break;
        case 504:
          message = '网关超时';
          break;
        default:
          message = `请求失败 (${status})`;
      }
    } else if (error.code === 'ECONNABORTED' || error.code === 'ETIMEDOUT') {
      message = '请求超时，请检查网络';
    } else if (error.message) {
      message = error.message;
    }

    console.error(`[AxiosUtil] Error: ${message}`);
  }

  /**
   * 获取存储的 token
   */
  private async getToken(): Promise<string | null> {
    try {
      const prefs = await preferences.getPreferences(this.context, this.preferencesName);
      const token = await prefs.get(this.tokenKey, '') as string;
      console.log('[AxiosUtil] Get token:', token)
      return token || null;
    } catch (error) {
      const err = error as Error;
      console.error('[AxiosUtil] Get token error:', JSON.stringify(err));
      return null;
    }
  }

  /**
   * 设置 token
   */
  async setToken(token: string): Promise<void> {
    try {
      const prefs = await preferences.getPreferences(this.context, this.preferencesName);
      await prefs.put(this.tokenKey, token);
      await prefs.flush();
      console.info('[AxiosUtil] Token saved successfully');
    } catch (error) {
      const err = error as Error;
      console.error('[AxiosUtil] Set token error:', JSON.stringify(err));
    }
  }

  /**
   * 清除 token
   */
  async clearToken(): Promise<void> {
    try {
      const prefs = await preferences.getPreferences(this.context, this.preferencesName);
      await prefs.delete(this.tokenKey);
      await prefs.flush();
      console.info('[AxiosUtil] Token cleared successfully');
    } catch (error) {
      const err = error as Error;
      console.error('[AxiosUtil] Clear token error:', JSON.stringify(err));
    }
  }

  private async navigateToLogin(): Promise<void> {
    try {
      HMRouterMgr.replace({ pageUrl: 'LoginView' })
      console.info('[AxiosUtil] Navigate to login page success');
    } catch (error) {
      console.error('[AxiosUtil] Navigate to login failed:', JSON.stringify(error));
    }
  }


  /**
   * 设置加载状态回调
   */
  setLoadingCallback(callback: LoadingCallback): void {
    this.loadingCallback = callback;
  }

  /**
   * 显示加载状态
   */
  private showLoading(): void {
    if (this.loadingCallback) {
      this.loadingCallback(true);
    }
  }

  /**
   * 隐藏加载状态
   */
  private hideLoading(): void {
    if (this.loadingCallback) {
      this.loadingCallback(false);
    }
  }

  /**
   * 处理请求队列
   */
  private async processQueue(): Promise<void> {
    if (this.activeCount >= this.maxConcurrent || this.requestQueue.length === 0) {
      return;
    }

    const item: QueueItem | undefined = this.requestQueue.shift();
    if (!item) {
      return;
    }

    this.activeCount++;

    try {
      const response: AxiosResponse = await this.executeWithRetry(item.config);
      item.resolve(response);
    } catch (error) {
      item.reject(error instanceof Error ? error : new Error(String(error)));
    } finally {
      this.activeCount--;
      this.processQueue();
    }
  }

  /**
   * 执行请求并支持重试
   */
  private async executeWithRetry(config: InternalAxiosRequestConfig): Promise<AxiosResponse> {
    const retryCount = this.getRetryCount(config);
    const maxAttempts = retryCount > 0 ? retryCount : this.maxRetry;
    let lastError: Error = new Error('Unknown error');

    for (let attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        return await this.instance.request<ResponseData>(config);
      } catch (error) {
        if (error instanceof Error) {
          lastError = error;
        } else {
          lastError = new Error('Request failed');
        }

        // 检查是否可重试的错误
        const shouldRetry = this.isRetryableError(lastError);
        if (!shouldRetry || attempt === maxAttempts - 1) {
          throw lastError;
        }

        // 指数退避延迟
        const delay = this.retryDelay * Math.pow(2, attempt);
        console.log(`[AxiosUtil] Request failed, retrying in ${delay}ms (attempt ${attempt + 1}/${maxAttempts})`);
        await new Promise<void>(resolve => setTimeout(resolve, delay));
      }
    }

    throw lastError;
  }

  /**
   * 判断错误是否可重试
   */
  private isRetryableError(error: Error): boolean {
    if (!(error instanceof AxiosError)) {
      return false;
    }

    // 超时错误
    if (error.code === 'ECONNABORTED' || error.code === 'ETIMEDOUT') {
      return true;
    }

    // 特定HTTP状态码可重试
    const retryableStatus = [408, 429, 500, 502, 503, 504];
    if (error.response && retryableStatus.includes(error.response.status)) {
      return true;
    }

    return false;
  }

  /**
   * 队列请求
   */
  private queuedRequest<T = ResponseData>(config: InternalAxiosRequestConfig): Promise<AxiosResponse<T>> {
    return new Promise<AxiosResponse<T>>((resolve: (value: AxiosResponse<T>) => void,
      reject: (reason: Error) => void): void => {
      this.requestQueue.push({
        config,
        resolve: resolve as (value: AxiosResponse) => void,
        reject
      });
      this.processQueue();
    });
  }

  /**
   * 构建 axios 配置
   */
  private buildConfig(config?: RequestConfig): AxiosRequestConfig {
    const axiosConfig: AxiosRequestConfig = {};

    if (config) {
      if (config.url) {
        axiosConfig.url = config.url;
      }
      if (config.method) {
        axiosConfig.method = config.method as 'get' | 'post' | 'put' | 'delete' | 'patch';
      }
      if (config.params) {
        axiosConfig.params = config.params;
      }
      if (config.data) {
        axiosConfig.data = config.data;
      }
      if (config.headers) {
        axiosConfig.headers = config.headers;
      }
      if (config.timeout) {
        axiosConfig.timeout = config.timeout;
      }
      if (config.signal) {
        axiosConfig.signal = config.signal;
      }

      // 将自定义属性挂载到 config 对象上
      if (config.skipLoading) {
        this.setSkipLoading(axiosConfig as InternalAxiosRequestConfig, true);
      }
      if (config.skipAuth) {
        this.setSkipAuth(axiosConfig as InternalAxiosRequestConfig, true);
      }
      if (config.retryCount) {
        this.setRetryCount(axiosConfig as InternalAxiosRequestConfig, config.retryCount);
      }
    }

    return axiosConfig;
  }


  /**
   * GET 请求
   */
  async get<T = ResponseData>(
    url: string,
    params?: Record<string, string | number | boolean>,
    config?: RequestConfig
  ): Promise<ApiResponse<T>> {
    const axiosConfig: AxiosRequestConfig = this.buildConfig(config);
    axiosConfig.url = url;
    axiosConfig.method = 'get';
    if (params) {
      const filteredParams: Record<string, string | number | boolean> = {};
      Object.keys(params).forEach((key: string): void => {
        const value = params[key];
        if (value !== '' && value !== null && value !== undefined) {
          filteredParams[key] = value;
        }
      });
      axiosConfig.params = filteredParams;
    }

    const response: AxiosResponse<ResponseData> =
      await this.queuedRequest<ResponseData>(axiosConfig as InternalAxiosRequestConfig);

    // 提取响应数据
    const data = response.data;
    if (typeof data === 'object' && data !== null) {
      const respData = data as ResponseData;
      if (respData.code !== undefined) {
        return {
          code: Number(respData.code),
          data: respData.data as T,
          message: String(respData.message || ''),
          timestamp: Number(respData.timestamp || Date.now())
        };
      }
    }

    // 直接返回数据 (如视频URL)
    return {
      code: response.status,
      data: data as T,
      message: 'success',
      timestamp: Date.now()
    };
  }

  /**
   * POST 请求
   */
  async post<T = ResponseData>(
    url: string,
    data?: RequestData,
    config?: RequestConfig
  ): Promise<ApiResponse<T>> {
    const axiosConfig: AxiosRequestConfig = this.buildConfig(config);
    axiosConfig.url = url;
    axiosConfig.method = 'post';
    if (data) {
      axiosConfig.data = data;
    }

    const response: AxiosResponse<ResponseData> =
      await this.queuedRequest<ResponseData>(axiosConfig as InternalAxiosRequestConfig);
    const responseData = response.data;

    if (typeof responseData === 'object' && responseData !== null) {
      const respData = responseData as ResponseData;
      if (respData.code !== undefined) {
        return {
          code: Number(respData.code),
          data: respData.data as T,
          message: String(respData.message || ''),
          timestamp: Number(respData.timestamp || Date.now())
        };
      }
    }

    return {
      code: response.status,
      data: responseData as T,
      message: 'success',
      timestamp: Date.now()
    };
  }

  /**
   * PUT 请求
   */
  async put<T = ResponseData>(
    url: string,
    data?: RequestData,
    config?: RequestConfig
  ): Promise<ApiResponse<T>> {
    const axiosConfig: AxiosRequestConfig = this.buildConfig(config);
    axiosConfig.url = url;
    axiosConfig.method = 'put';
    if (data) {
      axiosConfig.data = data;
    }

    const response: AxiosResponse<ResponseData> =
      await this.queuedRequest<ResponseData>(axiosConfig as InternalAxiosRequestConfig);
    const responseData = response.data;

    if (typeof responseData === 'object' && responseData !== null) {
      const respData = responseData as ResponseData;
      if (respData.code !== undefined) {
        return {
          code: Number(respData.code),
          data: respData.data as T,
          message: String(respData.message || ''),
          timestamp: Number(respData.timestamp || Date.now())
        };
      }
    }

    return {
      code: response.status,
      data: responseData as T,
      message: 'success',
      timestamp: Date.now()
    };
  }

  /**
   * DELETE 请求
   */
  async delete<T = ResponseData>(
    url: string,
    params?: Record<string, string | number | boolean>,
    config?: RequestConfig
  ): Promise<ApiResponse<T>> {
    const axiosConfig: AxiosRequestConfig = this.buildConfig(config);
    axiosConfig.url = url;
    axiosConfig.method = 'delete';
    if (params) {
      axiosConfig.params = params;
    }

    const response: AxiosResponse<ResponseData> =
      await this.queuedRequest<ResponseData>(axiosConfig as InternalAxiosRequestConfig);
    const responseData = response.data;

    if (typeof responseData === 'object' && responseData !== null) {
      const respData = responseData as ResponseData;
      if (respData.code !== undefined) {
        return {
          code: Number(respData.code),
          data: respData.data as T,
          message: String(respData.message || ''),
          timestamp: Number(respData.timestamp || Date.now())
        };
      }
    }

    return {
      code: response.status,
      data: responseData as T,
      message: 'success',
      timestamp: Date.now()
    };
  }

  /**
   * PATCH 请求
   */
  async patch<T = ResponseData>(
    url: string,
    data?: RequestData,
    config?: RequestConfig
  ): Promise<ApiResponse<T>> {
    const axiosConfig: AxiosRequestConfig = this.buildConfig(config);
    axiosConfig.url = url;
    axiosConfig.method = 'patch';
    if (data) {
      axiosConfig.data = data;
    }

    const response: AxiosResponse<ResponseData> =
      await this.queuedRequest<ResponseData>(axiosConfig as InternalAxiosRequestConfig);
    const responseData = response.data;

    if (typeof responseData === 'object' && responseData !== null) {
      const respData = responseData as ResponseData;
      if (respData.code !== undefined) {
        return {
          code: Number(respData.code),
          data: respData.data as T,
          message: String(respData.message || ''),
          timestamp: Number(respData.timestamp || Date.now())
        };
      }
    }

    return {
      code: response.status,
      data: responseData as T,
      message: 'success',
      timestamp: Date.now()
    };
  }

  /**
   * 上传文件
   */
  async upload<T = ResponseData>(
    url: string,
    fileUri: string,
    additionalData?: Record<string, string>,
    onProgress?: UploadProgressCallback
  ): Promise<ApiResponse<T>> {
    const formData: AxiosFormData = new AxiosFormData();
    formData.append('file', fileUri);

    if (additionalData) {
      Object.keys(additionalData).forEach((key: string): void => {
        formData.append(key, additionalData[key]);
      });
    }

    const response: AxiosResponse<ResponseData> =
      await this.instance.post<ResponseData>(url, formData, {
        headers: { 'Content-Type': 'multipart/form-data' },
        context: this.context,
        onUploadProgress: onProgress
      } as AxiosRequestConfig);

    const responseData = response.data;

    if (typeof responseData === 'object' && responseData !== null) {
      const respData = responseData as ResponseData;
      if (respData.code !== undefined) {
        return {
          code: Number(respData.code),
          data: respData.data as T,
          message: String(respData.message || ''),
          timestamp: Number(respData.timestamp || Date.now())
        };
      }
    }

    return {
      code: response.status,
      data: responseData as T,
      message: 'success',
      timestamp: Date.now()
    };
  }

  /**
   * 上传多个文件
   */
  async uploadMultiple<T = ResponseData>(
    url: string,
    fileUris: string[],
    fileFieldName: string = 'files',
    additionalData?: Record<string, string>,
    onProgress?: UploadProgressCallback
  ): Promise<ApiResponse<T>> {
    const formData: AxiosFormData = new AxiosFormData();

    fileUris.forEach((uri: string, index: number): void => {
      formData.append(`${fileFieldName}[${index}]`, uri);
    });

    if (additionalData) {
      Object.keys(additionalData).forEach((key: string): void => {
        formData.append(key, additionalData[key]);
      });
    }

    const response: AxiosResponse<ResponseData> =
      await this.instance.post<ResponseData>(url, formData, {
        headers: { 'Content-Type': 'multipart/form-data' },
        context: this.context,
        onUploadProgress: onProgress
      } as AxiosRequestConfig);

    const responseData = response.data;

    if (typeof responseData === 'object' && responseData !== null) {
      const respData = responseData as ResponseData;
      if (respData.code !== undefined) {
        return {
          code: Number(respData.code),
          data: respData.data as T,
          message: String(respData.message || ''),
          timestamp: Number(respData.timestamp || Date.now())
        };
      }
    }

    return {
      code: response.status,
      data: responseData as T,
      message: 'success',
      timestamp: Date.now()
    };
  }

  /**
   * 下载文件
   */
  async download(
    url: string,
    filePath: string,
    onProgress?: DownloadProgressCallback
  ): Promise<AxiosResponse> {
    const response: AxiosResponse = await this.instance.get(url, {
      filePath: filePath,
      context: this.context,
      onDownloadProgress: onProgress,
      responseType: 'string'
    } as AxiosRequestConfig);

    return response;
  }

  /**
   * 创建取消控制器
   */
  static createAbortController(): IAbortController {
    const abortedState: AbortState = { value: false };

    const signal: GenericAbortSignal = {
      aborted: false,
      addEventListener: (): void => {
      },
      removeEventListener: (): void => {
      }
    };

    return {
      signal: signal,
      abort: (reason?: AbortReason): void => {
        abortedState.value = true;
        abortedState.reason = reason;
      }
    };
  }

  /**
   * 设置基础 URL
   */
  setBaseURL(baseURL: string): void {
    this.instance.defaults.baseURL = baseURL;
  }

  /**
   * 获取基础 URL
   */
  getBaseURL(): string {
    return this.instance.defaults.baseURL || '';
  }

  /**
   * 设置超时时间
   */
  setTimeout(timeout: number): void {
    this.instance.defaults.timeout = timeout;
  }

  /**
   * 设置最大并发数
   */
  setMaxConcurrent(max: number): void {
    this.maxConcurrent = max;
  }

  /**
   * 设置最大重试次数
   */
  setMaxRetry(max: number): void {
    this.maxRetry = max;
  }

  /**
   * 设置重试延迟（毫秒）
   */
  setRetryDelay(delay: number): void {
    this.retryDelay = delay;
  }


  /**
   * 设置默认请求头
   */
  setDefaultHeader(key: string, value: string): void {
    const headers = this.instance.defaults.headers;
    if (typeof headers === 'object' && headers !== null) {
      const headersObj = headers as Record<string, Record<string, string | undefined> | undefined>;
      const common = headersObj.common;
      if (common) {
        common[key] = value;
      }
    }
  }

  /**
   * 删除默认请求头
   */
  removeDefaultHeader(key: string): void {
    const headers = this.instance.defaults.headers;
    if (typeof headers === 'object' && headers !== null) {
      const headersObj = headers as Record<string, Record<string, string | undefined> | undefined>;
      const common = headersObj.common;
      if (common) {
        common[key] = undefined;
      }
    }
  }

  /**
   * 获取实例
   */
  getInstance(): AxiosInstance {
    return this.instance;
  }

  /**
   * 取消所有活跃请求
   */
  cancelAllRequests(): void {
    this.requestQueue = [];
    this.activeRequests.clear();
  }

  // ==================== 视频API专用方法 ====================
  // ksvideo API 文档: https://api.mmp.cc/doc/ksvideo.html
  //
  // 使用示例:
  // 1. 获取视频URL (mp4格式):
  //    const videoUrl = await axiosUtil.getVideoUrl(VideoCategoryId.JK);
  //
  // 2. 获取视频详细数据 (json格式):
  //    const videoData = await axiosUtil.getVideoJson(VideoCategoryId.JK);
  //
  // 3. 使用通用方法:
  //    const response = await axiosUtil.getVideo({ type: 'mp4', id: VideoCategoryId.JK });
  //
  // ========================================================

  /**
   * 获取视频数据 - ksvideo API 专用
   * @param params 视频请求参数
   * @returns Promise<ApiResponse<IVideoData>>
   */
  async getVideo(params: IVideoRequestParams): Promise<ApiResponse<IVideoData>> {
    return this.get<IVideoData>('ksvideo', {
      "type": params.type || 'mp4',
      "id": params.id
    });
  }

  /**
   * 获取视频URL - 快捷方法
   * @param categoryId 视频分类ID
   * @returns Promise<string> 视频URL
   */
  async getVideoUrl(categoryId: VideoCategoryId): Promise<string> {
    console.log('[getVideoUrl] 开始获取视频, categoryId:', categoryId);

    const response = await this.get<IVideoData>('ksvideo', {
      "type": 'mp4',
      "id": categoryId
    });

    console.log('[getVideoUrl] 响应数据:', JSON.stringify(response));

    if (response.code === 200 && response.data) {
      // API直接返回字符串URL,不是对象
      const data = response.data;
      console.log('[getVideoUrl] 提取data:', data);

      if (typeof data === 'string') {
        return data;
      }
      // 兼容对象格式 { url: "..." }
      if (typeof data === 'object' && data && (data as IVideoData).url !== undefined) {
        return (data as Record<string, string>).url;
      }
    }

    throw new Error(`获取视频失败: ${response.message}`);
  }

  /**
   * 获取视频JSON数据 - 快捷方法
   * @param categoryId 视频分类ID
   * @returns Promise<IVideoData> 视频详细数据
   */
  async getVideoJson(categoryId: VideoCategoryId): Promise<IVideoData> {
    const response = await this.get<IVideoData>('ksvideo', {
      "type": 'json',
      "id": categoryId
    });

    if (response.code === 200 && response.data) {
      return response.data;
    }

    throw new Error(`获取视频数据失败: ${response.message}`);
  }
}

/**
 * 导出单例工厂函数
 */
let axiosUtilInstance: AxiosUtil | null = null;

export function initAxiosUtil(context: Context, baseURL?: string): AxiosUtil {
  if (!axiosUtilInstance) {
    axiosUtilInstance = new AxiosUtil(context, baseURL);
  }
  return axiosUtilInstance;
}

export function getAxiosUtil(): AxiosUtil | null {
  return axiosUtilInstance;
}



