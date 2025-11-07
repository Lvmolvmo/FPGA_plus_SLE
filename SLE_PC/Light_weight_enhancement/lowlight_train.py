import torch
import torch.optim
import os
import argparse
import dataloader
import model
import Myloss
import torch.nn as nn


def weights_init(m):
    classname = m.__class__.__name__
    if classname.find('Conv') != -1:
        m.weight.data.normal_(0.0, 0.02)
    elif classname.find('BatchNorm') != -1:
        m.weight.data.normal_(1.0, 0.02)
        m.bias.data.fill_(0)


def train(config):
    os.environ['CUDA_VISIBLE_DEVICES'] = '0'
    scale_factor = config.scale_factor
    SLE_net = model.enhance_net_nopool(scale_factor).cuda()

    if config.load_pretrain == True:
        SLE_net.load_state_dict(torch.load(config.pretrain_dir))

    # 修改数据加载器，加载配对数据
    train_dataset = dataloader.paired_lowlight_loader(
        config.lowlight_images_path,
        config.normal_light_images_path
    )

    train_loader = torch.utils.data.DataLoader(
        train_dataset,
        batch_size=config.train_batch_size,
        shuffle=True,
        num_workers=config.num_workers,
        pin_memory=True
    )


    L_color = Myloss.L_color()
    L_spa = Myloss.L_spa()
    L_TV = Myloss.L_TV()
    L_exp=Myloss.L_exp(16)

    optimizer = torch.optim.Adam(SLE_net.parameters(), lr=config.lr, weight_decay=config.weight_decay)

    SLE_net.train()

    for epoch in range(config.num_epochs):
        print(epoch)
        for iteration, (img_lowlight, img_normal) in enumerate(train_loader):
            img_lowlight = img_lowlight.cuda()
            img_normal = img_normal.cuda()  # 正常光图像作为监督信号

            enhanced_image, A = SLE_net(img_lowlight)


            # 可选：添加正则化损失
            loss_tv = config.tv_weight * L_TV(A)
            loss_color = config.color_weight * torch.mean(L_color(enhanced_image,img_normal))
            loss_spa = config.spa_weight * torch.mean(L_spa(enhanced_image, img_lowlight))*0
            loss_exp=L_exp(enhanced_image,0.55)

            # 总损失
            loss =  loss_tv + loss_color + loss_spa+loss_exp*10
            print(loss_spa)
            optimizer.zero_grad()
            loss.backward()
            torch.nn.utils.clip_grad_norm(SLE_net.parameters(), config.grad_clip_norm)
            optimizer.step()



            if ((iteration + 1) % config.snapshot_iter) == 0:
                torch.save(SLE_net.state_dict(), config.snapshots_folder + f"Epoch_{epoch}_Iter_{iteration + 1}.pth")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()

    # Input Parameters
    parser.add_argument('--lowlight_images_path', type=str, default="data/train/low/")
    parser.add_argument('--normal_light_images_path', type=str, default="data/train/high/")
    parser.add_argument('--lr', type=float, default=0.0001)
    parser.add_argument('--weight_decay', type=float, default=0.0001)
    parser.add_argument('--grad_clip_norm', type=float, default=0.1)
    parser.add_argument('--num_epochs', type=int, default=100)
    parser.add_argument('--train_batch_size', type=int, default=8)
    parser.add_argument('--val_batch_size', type=int, default=8)
    parser.add_argument('--num_workers', type=int, default=4)
    parser.add_argument('--display_iter', type=int, default=10)
    parser.add_argument('--snapshot_iter', type=int, default=1)
    parser.add_argument('--scale_factor', type=int, default=1)
    parser.add_argument('--snapshots_folder', type=str, default="snapshots_supervised/")
    parser.add_argument('--load_pretrain', type=bool, default=False)
    parser.add_argument('--pretrain_dir', type=str, default="snapshots/Epoch99.pth")

    # 有监督训练损失权重
    parser.add_argument('--l1_weight', type=float, default=1.0)
    parser.add_argument('--l2_weight', type=float, default=0.5)
    parser.add_argument('--tv_weight', type=float, default=1600)
    parser.add_argument('--color_weight', type=float, default=1.0)
    parser.add_argument('--spa_weight', type=float, default=1.0)

    config = parser.parse_args()

    if not os.path.exists(config.snapshots_folder):
        os.makedirs(config.snapshots_folder)

    train(config)