# mooncsv

用 [MoonBit](https://www.moonbitlang.com/) 写的轻量 CSV 命令行工具：**看懂一列数据、挑出需要的列**。

`cut` / `awk` 遇到带逗号、引号、换行的字段就容易出错；mooncsv 按 RFC 4180 解析 CSV，在此之上提供列统计与列选择，输出人类可读、结果可复现。

> 状态：v0.1.0 · 骨架已完成，`stats` 与 `select` 两个命令可用，其余命令在路线图里。

## 功能状态

| 命令 | 状态 | 说明 |
| --- | --- | --- |
| `stats` | ✅ 已实现 | 每列的类型、行数、空值数、唯一值数、min/max、均值/中位数、Top 5 高频值 |
| `select` | ✅ 已实现 | 按列名或 1-based 序号保留、删除、重排列 |
| `filter` | ⏳ 计划中 | 按条件筛选行 |
| `sort` | ⏳ 计划中 | 按列排序（数字感知、空值靠后） |
| `convert` | ⏳ 计划中 | CSV → JSON / JSONL / Markdown 表格 / TSV |
| `format` | ⏳ 计划中 | 终端对齐表格、改分隔符/换行符 |

## 环境要求

- MoonBit 工具链（本项目在 `moon 0.1.20261218` 上开发，`moon version` 查看）
- git

依赖由 MoonBit 包管理器自动拉取，无需手工安装：

- `moonbitlang/core/encoding/csv`（标准库，负责 RFC 4180 解析）
- `moonbitlang/x/fs`（读取输入文件）

## 快速开始

```bash
# 跑测试（33 个）
moon test

# 查看示例数据的列统计
moon run cmd/main -- stats examples/sales.csv

# 只保留 region / product / units 三列
moon run cmd/main -- select -c region,product,units examples/sales.csv
```

`stats examples/sales.csv` 的真实输出：

```text
#1  order_id
    type: int   rows: 10   empty: 0   unique: 10
    min: 1001   max: 1010
    mean: 1005.5   median: 1005.5
    top: 1001 (1), 1002 (1), 1003 (1), 1004 (1), 1005 (1)

#3  region
    type: text   rows: 10   empty: 0   unique: 4
    min: East   max: West
    top: East (4), West (3), North (2), South (1)

#5  units
    type: int   rows: 10   empty: 1   unique: 9
    min: 1   max: 20
    mean: 7.7778   median: 5
    top: 1 (1), 12 (1), 15 (1), 2 (1), 20 (1)

#6  unit_price
    type: float   rows: 10   empty: 0   unique: 6
    min: 18.75   max: 120
    mean: 58.297   median: 48.375
    top: 19.99 (3), 120.00 (2), 49.50 (2), 118.00 (1), 18.75 (1)
```

（上面只摘了 4 列，完整输出共 8 列。）

`select -c region,product,units examples/sales.csv` 的输出：

```csv
region,product,units
East,Widget,12
West,Gadget,3
East,Widget,20
North,Doohickey,1
West,Widget,8
East,Gadget,5
South,Doohickey,2
North,Widget,15
East,Gadget,4
West,Doohickey,
```

## 命令用法

### `mooncsv stats [options] <file.csv>`

| 选项 | 说明 |
| --- | --- |
| `-d, --delimiter <char>` | 字段分隔符，默认 `,`；制表符写 `\t` 或 `tab` |
| `--no-header` | 第一行也当数据，列名自动生成 `column1`、`column2`… |
| `-h, --help` | 显示帮助 |

列类型按非空单元格推断，顺序为 `empty → int → bool → float → text`。`unique` 与 `top` 按去空白后的非空值统计；`text` 列的 `min/max` 是逐码元的字典序（UTF-16，非 locale 排序）。

### `mooncsv select -c <specs> [options] <file.csv>`

`-c` 接受逗号分隔的列名或 1-based 序号，可混用、可重复；先按表头精确匹配，再按序号解析。其它选项同 `stats`。

```bash
mooncsv select -c 1,3 sales.csv     # 第 1 列和第 3 列
mooncsv select -c region,amount sales.csv
```

### 退出码

| 退出码 | 含义 |
| --- | --- |
| `0` | 成功 |
| `1` | 没带子命令（打印总帮助） |
| `2` | 参数错误、文件读不到、CSV 解析失败、列名不存在等；错误信息输出到 stderr |

## 作为库使用

在 MoonBit 项目里 `moon add ZhrZhr2022/mooncsv` 之后：

```moonbit nocheck
///|
test {
  let table = @mooncsv.parse_csv("region,amount\nEast,10\nWest,20\nNorth,30\n")
  let stats = @mooncsv.stats_for_column(table, 1)
  assert_eq(stats.kind.label(), "int")
  assert_eq(stats.mean, Some(20.0))
  assert_eq(stats.top[0], ("10", 1))
  let picked = @mooncsv.select_columns(table, ["amount", "region"])
  assert_eq(picked.headers, ["amount", "region"])
  assert_eq(
    @mooncsv.to_csv(picked),
    "amount,region\n10,East\n20,West\n30,North\n",
  )
}
```

公开 API 一览（由 `moon info` 生成于 `pkg.generated.mbti`）：

- `parse_csv(text, delimiter?, has_header?) -> Table raise MooncsvError`
- `to_csv(table, delimiter?, crlf?) -> String`
- `Table::{ nrows, ncols, column_index, column }`
- `infer_kind(values) -> ColumnKind`，`ColumnKind::{ label }`
- `stats_for_column(table, index) -> ColumnStats`，`column_stats(table, name) -> ColumnStats raise MooncsvError`
- `select_columns(table, columns) -> Table raise MooncsvError`，`drop_columns(table, columns) -> Table raise MooncsvError`，`resolve_column(table, spec) -> Int raise MooncsvError`
- `format_number(value, digits?) -> String`
- 错误类型 `MooncsvError`：`EmptyInput`、`MalformedCsv(String)`、`UnknownColumn(String)`、`EmptyColumnList`、`NoColumnsLeft`

## 设计边界与非目标

- **只处理 UTF-8**：输入文件以 UTF-8 读取；开头的 BOM 会被剥掉，其它编码暂不支持。
- **整表读入内存**：面向中小文件，不做流式读取；超大文件（百万行以上）不在 v0.1 目标内。
- **只做 RFC 4180 语义**：引号内逗号、换行、`""` 转义由标准库解析；引号外的前导空格保留原样。
- **宽松的行宽处理**：短行补空串，长行把表头扩展到 `columnN`，不因行宽不一致直接报错。
- **不修改单元格内容**：只有表头会 `trim`；数据值原样保留，统计时才按需去空白。
- **不依赖外部程序**：不调用 Python / awk / git，只依赖 MoonBit 工具链与上面两个库。

## 项目结构

```text
.
├── moon.mod                 # 模块清单（名称、版本、依赖）
├── moon.pkg                 # 根包依赖
├── mooncsv.mbt              # 包入口：version
├── errors.mbt               # MooncsvError 及其消息
├── table.mbt                # Table 数据模型与访问方法
├── csv.mbt                  # parse_csv / to_csv
├── infer.mbt                # 列类型推断
├── stats.mbt                # 列统计、数值格式化
├── select.mbt               # 列选择 / 删除 / 序号解析
├── csv_test.mbt             # 黑盒测试：解析与输出（13 个）
├── stats_test.mbt           # 黑盒测试：类型推断与统计（11 个）
├── select_test.mbt          # 黑盒测试：列选择（9 个）
├── cmd/main/
│   ├── moon.pkg
│   └── main.mbt             # 命令行入口与帮助文本
├── examples/sales.csv       # 10 行示例数据（含引号、逗号、空值）
└── .github/workflows/stable_check.yml   # CI：check / fmt / test
```

## 开发

```bash
moon check --deny-warn   # 类型检查（零警告）
moon test                # 跑全部测试
moon fmt                 # 格式化
moon info                # 更新 pkg.generated.mbti
```

路线图（按建议实现顺序）：

- [x] 项目骨架、CI、示例数据
- [x] `parse_csv` / `to_csv` 与测试
- [x] `stats`
- [x] `select`
- [ ] `sort`：`-k <col>`、`-r`、数字感知、空值靠后
- [ ] `filter`：`-c <col> -eq/-ne/-gt/-lt/-contains/-empty <v>`，多条件 AND
- [ ] `convert`：CSV → JSON / JSONL / Markdown 表格
- [ ] `format`：终端对齐表格、改分隔符与换行
- [ ] 无文件参数时从 stdin 读取，支持管道

## 参考与许可

- 本项目以 [Apache License 2.0](LICENSE) 发布。
- 功能划分参考了 Python 的 [csvkit](https://csvkit.readthedocs.io/)（MIT）；本项目是独立的 MoonBit 实现，没有移植或复制其代码。
- CSV 解析使用 MoonBit 标准库的 `moonbitlang/core/encoding/csv`，文件读取使用 `moonbitlang/x/fs`。
