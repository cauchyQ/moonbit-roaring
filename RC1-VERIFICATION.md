# MoonBit 1.0.0-rc1 本地复验

在旧提交 `36895c8` 与 `xcc-ordinary/moonbit-roaring@0.1.0` 的组合中，rc1 报 E4015。原 portable.mbt 第 16 行和 uint32_bitmap.mbt 第 358 行调用了 RoaringError 未提供的 to_string 方法。当前版本将两个入口统一到库内的 portable 解析器。原对照基准保留为文本，不参与编译。

2026-12-21 使用 moonc v1.0.0-rc1+3c0520448 在 WSL Ubuntu 的临时目录中对源码运行以下命令。每个目标均通过检查、构建和 81 项测试，独立消费程序也均输出 consumer OK。Native 使用 GCC，未验证 Windows MSVC。消费程序通过 moon.work 引用本地源码，不能代表已发布的 0.3.0。

~~~sh
moon check --target all --deny-warn
moon build --target all --deny-warn
moon test --target all --deny-warn
python3 verify_consumer.py
~~~

在 Windows 上使用相同版本的编译器及 pyroaring 1.2.0 运行 `python verify_croaring.py`。CRoaring 生成的空集、高位、Run、Bitmap 和随机样本通过导入验证。反向导出的 27 字节样本由 CRoaring 解码，完整集合与预期的 10,002 个值相同。

另用手工构造的全域 Run 数据验证无符号基数 4,294,967,296、最大值、紧凑编码字节一致性和有符号接口的越界拒绝。该测试不测量峰值内存或逐点插入性能。

## 2026-12-23 · Mooncakes 0.3.1 消费端复验

在 WSL Ubuntu 下使用 MoonBit v1.0.0-rc1+3c0520448 和 GCC。将此前通过 moon add 从 Mooncakes 下载的 0.3.1 包复制到 Linux 工作目录，执行 `moon check --target all --deny-warn` 和 `moon build --target all --deny-warn`，两项均通过。

将 verify_consumer.py 的临时工作区依赖指向上述包副本，再运行 `python3 verify_consumer.py`。Wasm、Wasm-GC、JS 和 Native 四个目标均输出 `consumer OK`。这次复验覆盖已发布包的构建和消费示例，依赖解析使用本地副本。
