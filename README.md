# xlog-hs

xlog-hs 是 Mars xlog 的 Haskell 解码库和命令行工具。支持 `0x01` 至 `0x0d` 共 13 种记录类型，包括原始载荷、XOR、raw DEFLATE、Zstd，以及使用 secp256k1 ECDH 和 TEA 的加密记录。CLI 可以解码单个文件，也可以并行处理一个目录。

## Usage

以下示例使用 Nix 构建提供的 `xlog` 命令。使用 Cabal 时，把 `xlog` 换成 `cabal run xlog-hs --`。

```bash
xlog app.xlog                                  # 输出 app.xlog.log
xlog app.xlog decoded.log                      # 指定输出文件
xlog                                           # 处理当前目录的 *.xlog
xlog --jobs 4 ./logs                            # 用 4 个 worker 处理指定目录
xlog --private-key-file server.key app.xlog    # 解码加密日志
xlog --strict --max-output 67108864 app.xlog   # 严格校验，单文件输出上限 64 MiB
xlog --help
```

目录处理只匹配直接位于该目录下的 `*.xlog` 文件，默认并发上限为可用逻辑 CPU 数。批处理会继续解码其他文件，并在任一文件失败时以非零状态退出。解码成功后，CLI 通过同目录临时文件原子替换目标文件。失败时保留已有输出。错误和诊断写入 stderr，解码内容按原始字节写入文件。

加密记录所需的私钥由 64 个十六进制字符表示，密钥文件允许首尾空白。CLI 优先读取 `--private-key-file` 指定的文件，否则尝试读取 `$XDG_CONFIG_HOME/xlog/private.key`，通常为 `~/.config/xlog/private.key`。

默认恢复模式会尝试跳过损坏的记录结构，并报告跳过的字节及发现的序号缺口。`--strict` 在遇到无效记录结构时立即失败。解密或解压失败在两种模式下都会返回错误。`--max-output BYTES` 设置单个文件的总输出上限，默认为 1 GiB。

库入口为 `Xlog.decodeXlog`。传入 `DecodeOptions` 和严格 `ByteString`，返回 `IO (Either DecodeError DecodeReport)`。成功报告包含解码字节、记录数和诊断。解码加密记录时，使用 `parsePrivateKey` 校验密钥，再将其传入 `DecodeOptions.privateKey`。默认单记录输入、单记录输出和整文件输出上限分别为 64 MiB、256 MiB 和 1 GiB。

## Build

Nix flake 提供锁定的工具链和 `x86_64-linux` 构建目标。

```bash
nix build .#xlog
./result/bin/xlog --help
```

该构建同时提供 `xlog` 和 `xlog-hs`，两者运行同一个程序。使用锁定的开发环境执行 Cabal 命令：

```bash
nix develop
cabal build all
```

使用本机工具链时，安装下节依赖后即可直接运行 `cabal build all`。修改 Cabal 依赖清单时同步更新 `nix/package.nix`。

## Dependencies

- 构建工具包括 GHC ≥ 9.2（含 `hsc2hs`）、Cabal、C99 编译器和 `pkg-config`。
- 系统开发库包括 zlib ≥ 1.2.11、libzstd ≥ 1.4.0 和 OpenSSL libcrypto ≥ 3.0。
- 库和 CLI 使用 `base`、`bytestring`、`binary`、`directory` 和 `filepath`。测试、样本生成器和基准还会使用 `process`、`text` 和 `time` 中的相应依赖，版本范围见 [xlog-hs.cabal](xlog-hs.cabal)。

## Arch

| 位置 | 职责 |
| --- | --- |
| `src/Xlog.hs`、`src/Xlog/Types.hs` | 公开解码入口、配置、错误和诊断类型 |
| `src/Xlog/Format.hs` | 解析记录头、校验长度与结束标记、重同步和拼接分块 |
| `src/Xlog/Crypto.hs` | 校验私钥、执行 XOR 和 16 轮 TEA 解密 |
| `src/Xlog/Decode.hs` | 按记录类型组织解码流程，通过 `Backend m` 注入解压和 ECDH 操作 |
| `src/Xlog/Native.hs`、`cbits/xlog_native.c` | 管理 FFI 缓冲区，调用 zlib、Zstd 和 OpenSSL |
| `app/Main.hs` | 解析参数、调度文件任务、写入输出并报告诊断 |

单个文件内按记录顺序解码，输出通过 `ByteString.Builder` 累积。每个 CLI worker 会读取整个输入文件，批处理的内存占用随文件大小、实际输出大小和并发数增长。

## Benchmark

仓库内的 `migration-bench` 使用确定性合成样本，对比当前 CLI 与指定的 C++ 基线程序。默认覆盖六个场景，包括加密和未加密的 raw DEFLATE、Zstd 单文件，以及混合压缩格式的目录。每个场景默认预热一次、测量五次，每次均逐字节校验输出。报告汇总中位耗时、吞吐量和每轮 CSV 样本。

```bash
cabal bench migration-bench --benchmark-options='--baseline /path/to/old-xlog'
```

Cabal 默认构建并使用当前项目的 `xlog-hs`。用 `--candidate` 可指定其他待测二进制。加密场景需要与基线兼容的密钥，默认读取 CLI 的 XDG 密钥路径，可通过 `--key-file` 覆盖。运行选项和测量方法见 [bench/README.md](bench/README.md)，已有结果见 [bench/RESULTS.md](bench/RESULTS.md) 和 [bench/PYTHON-RESULTS.md](bench/PYTHON-RESULTS.md)。

## Test

```bash
./scripts/check.sh                     # 构建并运行测试、Nix 格式检查和 ShellCheck
cabal test --test-show-details=direct  # 在 nix develop 环境中直接运行两套测试
```

- `xlog-hs-test`（`test/Main.hs`）覆盖全部记录类型、解密、解压、损坏记录、恢复和输出限制。
- `xlog-hs-cli-test`（`test/cli/Main.hs`）覆盖单文件和目录解码、并发、密钥读取、失败退出码及输出文件保护。Cabal 会自动构建被测 CLI。

测试读取 `test/fixtures/` 中的固定样本和预期输出。独立的 Haskell 生成器位于 `tools/fixtures/`，仅用公开测试标量 `1` 生成加密样本。以下命令可生成或校验样本。不同压缩库版本可能产生不同的压缩字节，因此逐字节重现检查单独运行。

```bash
cabal run generate-fixtures -- /tmp/xlog-fixtures
cabal run generate-fixtures -- --check test/fixtures
```
