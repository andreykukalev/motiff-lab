"""Makes the iPad's Core ML models of the piano transcription network Transkun (README.md): convert.py <folder>.

Writes TranskunNet.mlpackage (the network, one window of 16 seconds) and TranskunEdges.mlpackage (what it says of the
notes found: how hard and exactly when), and prints the shapes of the spectrum's windows that TranskunSpectrum.swift
keeps. The weights are the ones of the PyPI package `transkun`, only stored in half precision.
"""

import sys
from importlib import metadata, resources
from pathlib import Path

import coremltools as ct
import moduleconf
import numpy as np
import torch

FRAMES, BANDS, WINDOWS = 691, 229, 6
KEYS, FEATURES = 90, 256
NOTES = 256


class Net(torch.nn.Module):
    """The spectrum of a window -> the features of each key at each frame, and what scores its notes."""

    def __init__(self, model):
        super().__init__()
        self.backbone = model.backbone
        self.map = model.scorer.map
        self.register_buffer("keys", torch.tensor(model.targetMIDIPitch))

    def forward(self, spectrum):
        features = self.backbone(spectrum, outputIndices=self.keys)
        return features, self.map(features)


class Edges(torch.nn.Module):
    """The features at a note's first and last frames -> its velocity, its edges between frames, whether they are heard."""

    def __init__(self, model):
        super().__init__()
        self.velocity = model.velocityPredictor
        self.edges = model.refinedOFPredictor

    def forward(self, first, last):
        both = torch.cat([first, last, first * last], dim=-1)
        return self.velocity(both), self.edges(both)


class Fixed(torch.nn.Module):
    """A part of the network whose answer depends only on the input's shape, kept as that answer."""

    def __init__(self, answer):
        super().__init__()
        self.register_buffer("answer", answer.clone())

    def forward(self, *_):
        return self.answer


def load():
    folder = resources.files("transkun") / "pretrained"
    conf = moduleconf.parseFromFile(str(folder / "2.0.conf"))["Model"]
    model = conf.module.TransKun(conf=conf.config)
    saved = torch.load(str(folder / "2.0.pt"), map_location="cpu")
    model.load_state_dict(saved.get("best_state_dict", saved.get("state_dict")), strict=False)
    model.backbone.useGradientCheckpoint = False
    return model.eval()


def fix_positions(model, spectrum):
    """The position embeddings are the same for every window: they are worked out once, so Core ML need not."""
    names = ["posEmbedBuilder", "posEmbedBuilderAttnTF", "posEmbedBuilderAttnTE"]
    answers = {}
    hooks = [
        getattr(model.backbone, name).register_forward_hook(lambda _, __, answer, name=name: answers.__setitem__(name, answer))
        for name in names
    ]
    Net(model)(spectrum)
    for hook in hooks:
        hook.remove()
    for name in names:
        setattr(model.backbone, name, Fixed(answers[name]))


def save(module, inputs, names, outputs, path, about):
    module = module.eval()
    traced = torch.jit.trace(module, inputs, check_trace=False)
    model = ct.convert(
        traced,
        inputs=[ct.TensorType(name=name, shape=value.shape, dtype=np.float32) for name, value in zip(names, inputs)],
        outputs=[ct.TensorType(name=name) for name in outputs],
        minimum_deployment_target=ct.target.iOS17,
        compute_precision=ct.precision.FLOAT16,
    )
    model.author = "Yujia Yan"
    model.license = "MIT License, Copyright (c) 2021 Yujia Yan"
    model.version = metadata.version("transkun")
    model.short_description = f"{about} Converted from the PyPI package transkun, see tools/transkun/README.md."
    model.save(str(path))


def main():
    folder = Path(sys.argv[1])
    model = load()
    spectrum = torch.zeros(1, FRAMES, BANDS, WINDOWS)
    with torch.no_grad():
        fix_positions(model, spectrum)
        save(Net(model), (spectrum,), ["spectrum"], ["features", "score"], folder / "TranskunNet.mlpackage",
             "Transkun V2: the notes of 16 seconds of a piano, as scores for every key.")
        ends = torch.zeros(NOTES, FEATURES)
        save(Edges(model), (ends, ends), ["first", "last"], ["velocity", "edges"], folder / "TranskunEdges.mlpackage",
             "Transkun V2: how hard and exactly when each note found was played.")
        windows = model.framewiseFeatureExtractor.spectrogramExtractor.winGen
        print("centres", torch.sigmoid(windows.center).tolist())
        print("widths ", torch.sigmoid(windows.sigma).tolist())


if __name__ == "__main__":
    main()
