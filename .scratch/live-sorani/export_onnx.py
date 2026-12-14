#!/usr/bin/env python3
"""Convert the Amin-khattab Sorani Zipformer2 TorchScript release to sherpa-onnx's
streaming transducer layout: encoder.onnx, decoder.onnx, joiner.onnx, tokens.txt.

The TorchScript file can't be exported to ONNX directly, so this rebuilds the eager
model from icefall's own source at 3f848bb (the commit it was trained with), loads
the released weights, checks the outputs match TorchScript, and exports with the
wrapper logic, names and metadata of icefall's zipformer/export-onnx-streaming.py.

Usage: local/venv/bin/python -I export_onnx.py local/model local/onnx
Needs local/icefall/ (model source plus small k2/icefall.utils stand-ins).
"""
import shutil
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / "local" / "icefall"))

import onnx  # noqa: E402
import torch  # noqa: E402
from torch import nn  # noqa: E402

from decoder import Decoder  # noqa: E402
from joiner import Joiner  # noqa: E402
from scaling_converter import convert_scaled_to_non_scaled  # noqa: E402
from subsampling import Conv2dSubsampling  # noqa: E402
from zipformer import Zipformer2  # noqa: E402


def build(jit):
    g = jit.encoder.encoder._c.getattr
    encoder = Zipformer2(
        output_downsampling_factor=2, downsampling_factor=g("downsampling_factor"),
        num_encoder_layers=g("num_encoder_layers"), encoder_dim=g("encoder_dim"),
        encoder_unmasked_dim=g("encoder_unmasked_dim"), query_head_dim=g("query_head_dim"),
        pos_head_dim=4, value_head_dim=g("value_head_dim"), pos_dim=48, num_heads=g("num_heads"),
        feedforward_dim=(512, 768, 1024, 1536, 1024, 768), cnn_module_kernel=g("cnn_module_kernel"),
        dropout=0.0, warmup_batches=4000.0, causal=True,
        chunk_size=g("chunk_size"), left_context_frames=g("left_context_frames"))
    embed = Conv2dSubsampling(in_channels=80, out_channels=g("encoder_dim")[0], dropout=0.0)
    dec = Decoder(vocab_size=jit.decoder.vocab_size, decoder_dim=512,
                  blank_id=jit.decoder.blank_id, context_size=jit.decoder.context_size)
    joiner = Joiner(encoder_dim=max(g("encoder_dim")), decoder_dim=512, joiner_dim=512,
                    vocab_size=jit.decoder.vocab_size)
    sd = jit.state_dict()
    for mod, prefix in ((encoder, "encoder.encoder."), (embed, "encoder.encoder_embed."),
                        (dec, "decoder."), (joiner, "joiner.")):
        part = {k[len(prefix):]: v for k, v in sd.items() if k.startswith(prefix)}
        missing, unexpected = mod.load_state_dict(part, strict=False)
        if missing or unexpected:
            print(prefix, "missing:", missing[:5], "unexpected:", unexpected[:5])
    return encoder.eval(), embed.eval(), dec.eval(), joiner.eval()


class OnnxEncoder(nn.Module):
    """Same logic as icefall's export-onnx-streaming.py OnnxEncoder."""

    def __init__(self, encoder, encoder_embed, encoder_proj):
        super().__init__()
        self.encoder, self.encoder_embed, self.encoder_proj = encoder, encoder_embed, encoder_proj
        self.chunk_size = encoder.chunk_size[0]
        self.left_context_len = encoder.left_context_frames[0]
        self.pad_length = 7 + 2 * 3

    def forward(self, x, states):
        N = x.size(0)
        T = self.chunk_size * 2 + self.pad_length
        x_lens = torch.tensor([T] * N, device=x.device)
        x, x_lens, new_pad = self.encoder_embed.streaming_forward(x=x, x_lens=x_lens, cached_left_pad=states[-2])
        mask = torch.zeros(N, self.chunk_size, dtype=torch.int32)
        processed = torch.arange(self.left_context_len, device=x.device).expand(N, self.left_context_len)
        processed_lens = states[-1]
        processed = (processed_lens.unsqueeze(1) <= processed).to(torch.int32).flip(1)
        new_lens = processed_lens + x_lens
        mask = torch.cat([processed, mask], dim=1)
        out, _, new_states = self.encoder.streaming_forward(
            x=x.permute(1, 0, 2), x_lens=x_lens, states=states[:-2], src_key_padding_mask=mask)
        out = self.encoder_proj(out.permute(1, 0, 2))
        return out, new_states + [new_pad, new_lens.to(states[-1].dtype)]

    def get_init_states(self):
        s = self.encoder.get_init_states(1, torch.device("cpu"))
        s.append(self.encoder_embed.get_init_states(1, torch.device("cpu")))
        s.append(torch.zeros(1, dtype=torch.int64))
        return s


class OnnxDecoder(nn.Module):
    def __init__(self, decoder, proj):
        super().__init__()
        self.decoder, self.decoder_proj = decoder, proj

    def forward(self, y):
        return self.decoder_proj(self.decoder(y, need_pad=False).squeeze(1))


class OnnxJoiner(nn.Module):
    def __init__(self, output_linear):
        super().__init__()
        self.output_linear = output_linear

    def forward(self, encoder_out, decoder_out):
        return self.output_linear(torch.tanh(encoder_out + decoder_out))


def add_meta(path, meta):
    model = onnx.load(path)
    for k, v in meta.items():
        p = model.metadata_props.add()
        p.key, p.value = k, str(v)
    onnx.save(model, path)


def csv(t):
    return ",".join(map(str, t))


@torch.no_grad()
def check_matches(jit, enc):
    """Feed the same random chunks to TorchScript and the rebuilt model."""
    torch.manual_seed(0)
    T = enc.chunk_size * 2 + enc.pad_length
    js = jit.encoder.get_init_states(device=torch.device("cpu"))
    es = enc.get_init_states()
    worst = 0.0
    for _ in range(3):
        x = torch.randn(1, T, 80)
        jo, _, js = jit.encoder(x, torch.tensor([T], dtype=torch.int32), js)
        eo, es = enc(x, es)
        worst = max(worst, (jit.joiner.encoder_proj(jo) - eo).abs().max().item())
    print(f"rebuilt vs TorchScript, max difference over 3 chunks: {worst:.2e}")
    assert worst < 1e-3, worst


@torch.no_grad()
def main(src, out):
    src, out = Path(src), Path(out)
    out.mkdir(parents=True, exist_ok=True)
    jit = torch.jit.load(str(src / "model.pt"), map_location="cpu").eval()
    encoder, embed, dec, joiner = build(jit)
    convert_scaled_to_non_scaled(encoder, inplace=True)
    convert_scaled_to_non_scaled(embed, inplace=True)
    enc = OnnxEncoder(encoder, embed, joiner.encoder_proj).eval()
    check_matches(jit, enc)

    encoder.__class__.forward = encoder.__class__.streaming_forward
    states = enc.get_init_states()
    T = enc.chunk_size * 2 + enc.pad_length
    names_in, names_out = ["x"], ["encoder_out"]
    axes = {"x": {0: "N"}, "encoder_out": {0: "N"}}
    kinds = ["cached_key", "cached_nonlin_attn", "cached_val1", "cached_val2", "cached_conv1", "cached_conv2"]
    for i in range((len(states) - 2) // 6):
        for kind, ax in zip(kinds, [1, 1, 1, 1, 0, 0]):
            n = f"{kind}_{i}"
            names_in.append(n); names_out.append(f"new_{n}")
            axes[n] = {ax: "N"}; axes[f"new_{n}"] = {ax: "N"}
    for n in ("embed_states", "processed_lens"):
        names_in.append(n); names_out.append(f"new_{n}")
        axes[n] = {0: "N"}; axes[f"new_{n}"] = {0: "N"}
    torch.onnx.export(enc, (torch.rand(1, T, 80), states), str(out / "encoder.onnx"), opset_version=13,
                      input_names=names_in, output_names=names_out, dynamic_axes=axes, dynamo=False)
    ds = encoder.downsampling_factor
    add_meta(out / "encoder.onnx", {
        "model_type": "zipformer2", "version": 1, "model_author": "k2-fsa",
        "comment": "streaming zipformer2 (Amin-khattab Sorani, converted)",
        "decode_chunk_len": enc.chunk_size * 2, "T": T,
        "num_encoder_layers": csv(encoder.num_encoder_layers), "encoder_dims": csv(encoder.encoder_dim),
        "cnn_module_kernels": csv(encoder.cnn_module_kernel),
        "left_context_len": csv(enc.left_context_len // k for k in ds),
        "query_head_dims": csv(encoder.query_head_dim), "value_head_dims": csv(encoder.value_head_dim),
        "num_heads": csv(encoder.num_heads),
    })

    y = torch.zeros(1, dec.context_size, dtype=torch.int64)
    torch.onnx.export(OnnxDecoder(dec, joiner.decoder_proj).eval(), y, str(out / "decoder.onnx"),
                      opset_version=13, input_names=["y"], output_names=["decoder_out"],
                      dynamic_axes={"y": {0: "N"}, "decoder_out": {0: "N"}}, dynamo=False)
    add_meta(out / "decoder.onnx", {"context_size": dec.context_size, "vocab_size": dec.vocab_size})

    d = joiner.output_linear.weight.shape[1]
    torch.onnx.export(OnnxJoiner(joiner.output_linear), (torch.rand(1, d), torch.rand(1, d)),
                      str(out / "joiner.onnx"), opset_version=13,
                      input_names=["encoder_out", "decoder_out"], output_names=["logit"],
                      dynamic_axes={"encoder_out": {0: "N"}, "decoder_out": {0: "N"}, "logit": {0: "N"}},
                      dynamo=False)
    add_meta(out / "joiner.onnx", {"joiner_dim": d})
    shutil.copy(src / "tokens.txt", out / "tokens.txt")
    print("exported", sorted(p.name for p in out.iterdir()))


if __name__ == "__main__":
    main(*sys.argv[1:3])
