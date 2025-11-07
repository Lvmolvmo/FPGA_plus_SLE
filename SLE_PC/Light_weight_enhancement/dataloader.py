import torch
from torch.utils.data import Dataset
import cv2
import os
import glob
import random


class paired_lowlight_loader(Dataset):
    def __init__(self, lowlight_images_path, normal_light_images_path):
        self.lowlight_images = sorted(glob.glob(lowlight_images_path + "*.jpg"))
        self.normal_light_images = sorted(glob.glob(normal_light_images_path + "*.jpg"))

        # 确保两个列表长度相同且文件名对应
        assert len(self.lowlight_images) == len(self.normal_light_images), \
            "Number of low-light and normal-light images must be the same"

    def __getitem__(self, index):
        lowlight_image_path = self.lowlight_images[index]
        normal_light_image_path = self.normal_light_images[index]

        # 读取图像
        lowlight_image = cv2.imread(lowlight_image_path)
        normal_light_image = cv2.imread(normal_light_image_path)

        # 数据预处理
        lowlight_image = cv2.cvtColor(lowlight_image, cv2.COLOR_BGR2RGB)
        normal_light_image = cv2.cvtColor(normal_light_image, cv2.COLOR_BGR2RGB)

        lowlight_image = lowlight_image.astype('float32') / 255.0
        normal_light_image = normal_light_image.astype('float32') / 255.0

        # 转换为Tensor
        lowlight_image = torch.from_numpy(lowlight_image).permute(2, 0, 1)
        normal_light_image = torch.from_numpy(normal_light_image).permute(2, 0, 1)

        return lowlight_image, normal_light_image

    def __len__(self):
        return len(self.lowlight_images)