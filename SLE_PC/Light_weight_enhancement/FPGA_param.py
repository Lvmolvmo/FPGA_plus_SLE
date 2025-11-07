import torch
import torch.nn as nn
import numpy as np
from model import enhance_net_nopool


def float_to_fixed(x, bits=16, frac=8):

    scale = 2 ** frac
    max_val = 2 ** (bits - 1) - 1
    min_val = -2 ** (bits - 1)
    x_q = np.round(x * scale).astype(np.int32)
    x_q = np.clip(x_q, min_val, max_val)
    return x_q

# ========== 保存为 hex 文件 ==========
def save_to_hex(arr, filename, bits=16):
    with open(filename, "w") as f:
        for val in arr.flatten():
            if val < 0:
                val = (1 << bits) + val  # 转成补码
            f.write("{:04X}\n".format(val & 0xFFFF))  # 16bit 每行一个
    print(f"Saved {filename}, shape={arr.shape}")

# ========== 导出模型参数 ==========
def export_params(model_path, save_dir="./weights", bits=16, frac=8):
    model = enhance_net_nopool(scale_factor=1)
    model.load_state_dict(torch.load(model_path, map_location="cpu"))
    model.eval()

    conv_id = 0
    for name, module in model.named_modules():
        if isinstance(module, nn.Conv2d):
            conv_id += 1

            # 权重
            w = module.weight.data.cpu().numpy()
            w_q = float_to_fixed(w, bits=bits, frac=frac)
            save_to_hex(w_q, f"{save_dir}/conv{conv_id}_w.hex", bits=bits)

            # bias
            if module.bias is not None:
                b = module.bias.data.cpu().numpy()
                b_q = float_to_fixed(b, bits=bits, frac=frac)
                save_to_hex(b_q, f"{save_dir}/conv{conv_id}_b.hex", bits=bits)

    print("✅ All params exported!")

# ========== 执行 ==========
if __name__ == "__main__":
    export_params("snapshots_Zero_DCE++/Epoch99.pth", save_dir="./weights", bits=16, frac=8)
