---
title: 语音识别
---

## [拼音词组匹配替换](https://k2-fsa.github.io/sherpa/onnx/homophone-replacer/index.html){target='_blank'}

!!! note

    只支持对汉字进行替换。

api调用方式

```
 self.model = sherpa_onnx.OfflineRecognizer.from_sense_voice(
                    model=self.model_path,
                    tokens=self.tokens_path,
                    num_threads=2,
                    sample_rate=16000,
                    feature_dim=80,
                    decoding_method="greedy_search",
                    debug=False,
                    use_itn=True,
                    hr_lexicon="/app/core/providers/asr/lexicon.txt",                 # 必填，和 rule_fsts 配对
                    hr_rule_fsts="/app/core/providers/asr/replace.fst",     # 你的同音替换规则
                )
```


## SenseVoice


https://github.com/QwenAudio/SenseVoice/blob/main/README_zh.md

### 微调


#### 数据格式

```
{"key": "YOU0000008470_S0000238_punc_itn", "text_language": "<|en|>", "emo_target": "<|NEUTRAL|>", "event_target": "<|Speech|>", "with_or_wo_itn": "<|withitn|>", "target": "Including legal due diligence, subscription agreement, negotiation.", "source": "/cpfs01/shared/Group-speech/beinian.lzr/data/industrial_data/english_all/audio/YOU0000008470_S0000238.wav", "target_len": 7, "source_len": 140}
{"key": "AUD0000001556_S0007580", "text_language": "<|en|>", "emo_target": "<|NEUTRAL|>", "event_target": "<|Speech|>", "with_or_wo_itn": "<|woitn|>", "target": "there is a tendency to identify the self or take interest in what one has got used to", "source": "/cpfs01/shared/Group-speech/beinian.lzr/data/industrial_data/english_all/audio/AUD0000001556_S0007580.wav", "target_len": 18, "source_len": 360}
```