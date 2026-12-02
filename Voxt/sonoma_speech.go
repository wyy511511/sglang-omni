package main

import (
	"bytes"
	"context"
	"fmt"
	"os/exec"
	"path/filepath"
	"strings"

	"github.com/egoist/mygo"
	"github.com/sgl-project/sglang-omni/Voxt/internal/asr"
	"github.com/sgl-project/sglang-omni/Voxt/internal/local"
)

var sonomaModel = local.Model{ID: "asr.sonoma-whisper", Kind: local.ASR, Name: "Whisper Small (Sonoma)"}

type sonomaSpeech struct {
	local.Services
	directory string
}

func newSonomaSpeech(base local.Services) *sonomaSpeech {
	resources, _ := mygo.App.Path(mygo.PathResources)
	return &sonomaSpeech{base, filepath.Join(resources, "sonoma")}
}

func (s *sonomaSpeech) Installed(kind local.Kind) []local.Model {
	models := s.Services.Installed(kind)
	if kind == local.ASR {
		return append([]local.Model{sonomaModel}, models...)
	}
	return models
}

func (s *sonomaSpeech) ASR(ctx context.Context, id string) (asr.Provider, local.Model, error) {
	if id == sonomaModel.ID || id == "" {
		return s, sonomaModel, nil
	}
	return s.Services.ASR(ctx, id)
}

func (s *sonomaSpeech) Caps() asr.Caps { return asr.Caps{File: true, Prompt: true} }

func (s *sonomaSpeech) Transcribe(ctx context.Context, req asr.FileRequest) (asr.Result, error) {
	audio := req.Audio
	if req.Format != "wav" {
		audio = asr.WAV(audio, req.SampleRate)
	}
	language, _, _ := strings.Cut(strings.ToLower(req.Lang), "-")
	if language == "" {
		language = "auto"
	}
	args := []string{"-m", filepath.Join(s.directory, "ggml-small-q5_1.bin"), "-l", language, "-nt", "-np", "-otxt", "-of", "-", "-f", "-"}
	if req.Prompt != "" {
		args = append(args, "--prompt", req.Prompt)
	}
	cmd := exec.CommandContext(ctx, filepath.Join(s.directory, "whisper-cli"), args...)
	cmd.Stdin = bytes.NewReader(audio)
	output, err := cmd.Output()
	if err != nil {
		return asr.Result{}, fmt.Errorf("Whisper Small: %w", err)
	}
	return asr.Result{Text: strings.TrimSpace(string(output)), Model: sonomaModel.ID}, nil
}
