# mooncsv

用 [MoonBit](https://www.moonbitlang.com/) 写的轻量 CSV 命令行工具：**看懂一列数据、挑出需要的行和列**。

`cut` / `awk` 遇到带逗号、引号、换行的字段就容易出错；mooncsv 按 RFC 4180 解析 CSV，在此之上提供列统计、列选择、排序与条件筛选，输出人类可读、结果可复现。

> 状态：v0.1.0 · `stats`、`select`、`sort`、`filter` 四个命令可用，其余命令在路线图里。

## 功能状态

| 命令 | 状态 | 说明 |
| --- | --- | --- |
| `stats` | ✅ 已实现 | 每列的类型、行数、空值数、唯一值数、min/max、均值/中位数、Top 5 高频值 |
| `select` | ✅ 已实现 | 按列名或 1-based 序号保留、删除、重排列 |
| `sort` | ✅ 已实现 | 按一列或多列排序；数字列按数值排，空值始终靠后 |
| `filter` | ✅ 已实现 | 按条件筛行（比较、子串、空值），多个条件按 AND 组合 |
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
# 跑测试（54 个）
moon test

# 查看示例数据的列统计
moon run cmd/main -- stats examples/sales.csv

# 只保留 region / product / units 三列
moon run cmd/main -- select -c region,product,units examples/sales.csv

# 按销量从高到低排
moon run cmd/main -- sort -k units -r examples/sales.csv

# 东区、销量大于 10 的订单
moon run cmd/main -- filter -c region -eq East -c units -gt 10 examples/sales.csv
```

`stats examples/sales.csv` 的真实输出（只摘 3 列，完整为 8 列）：

```text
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

`sort -k units -r examples/sales.csv` 的输出（units 为空的那行排在最后）：

```csv
order_id,date,region,product,units,unit_price,paid,note
1003,2026-11-09,East,Widget,20,18.75,true,Bulk order
1008,2026-11-30,North,Widget,15,19.99,true,Repeat customer
1001,2026-11-02,East,Widget,12,19.99,true,"Ships in 2 days, gift wrap"
1005,2026-11-15,West,Widget,8,19.99,true,
1006,2026-11-21,East,Gadget,5,47.25,true,
1009,2026-12-03,East,Gadget,4,49.50,true,
1002,2026-11-05,West,Gadget,3,49.50,true,
1007,2026-11-25,South,Doohickey,2,118.00,false,
1004,2026-11-12,North,Doohickey,1,120.00,false,"Backordered, ""urgent"""
1010,2026-12-08,West,Doohickey,,120.00,false,Price pending
```

`filter -c region -eq East -c units -gt 10 examples/sales.csv` 的输出：

```csv
order_id,date,region,product,units,unit_price,paid,note
1001,2026-11-02,East,Widget,12,19.99,true,"Ships in 2 days, gift wrap"
1003,2026-11-09,East,Widget,20,18.75,true,Bulk order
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

### `mooncsv sort -k <specs> [options] <file.csv>`

| 选项 | 说明 |
| --- | --- |
| `-k, --key <specs>` | 排序键，逗号分隔或重复写多次；列名或 1-based 序号，前面的键优先 |
| `-r, --reverse` | 反向排序（空值仍在最后） |
| `--no-header` | 第一行也当数据 |
| `-d, --delimiter <char>` | 字段分隔符 |
| `-h, --help` | 显示帮助 |

规则：`int` / `float` 列按数值比较（所以 `2` 排在 `10` 前），其它列按文本比较；单元格先去掉首尾空白；值相同的行保持原有先后顺序；空单元格不管升序降序都排在最后。

```bash
mooncsv sort -k units -r sales.csv           # 按 units 降序
mooncsv sort -k region,units sales.csv       # 先 region 再 units
mooncsv sort -k 3 -k 5 -r sales.csv          # 按第 3、第 5 列降序
```

### `mooncsv filter -c <column> <operator> [value] ... <file.csv>`

每出现一次 `-c` 就是一个条件，所有条件同时满足才保留（AND）。

| 运算符 | 含义 |
| --- | --- |
| `-eq` / `-ne` | 等于 / 不等于 |
| `-gt` / `-ge` / `-lt` / `-le` | 大于 / 大于等于 / 小于 / 小于等于（不会匹配空单元格） |
| `-contains` / `-starts-with` / `-ends-with` | 子串包含 / 前缀 / 后缀（区分大小写） |
| `-empty` / `-not-empty` | 单元格为空 / 不为空（不需要值） |

规则：单元格和值都先去掉首尾空白；`int` / `float` 列的 `-eq` 到 `-le` 在两边都能解析成数字时按数值比较（`19.99` 与 `19.990` 相等），否则退回文本比较；`bool` 列的 `-eq` / `-ne` 不区分大小写；文本列的 `-ge` 等按字典序比较，ISO 日期（`2026-12-03`）可以直接用。

```bash
mooncsv filter -c region -eq East sales.csv
mooncsv filter -c units -gt 5 -c paid -eq true sales.csv
mooncsv filter -c note -contains gift -c units -not-empty sales.csv
```

### 退出码

| 退出码 | 含义 |
| --- | --- |
| `0` | 成功 |
| `1` | 没带子命令（打印总帮助） |
| `2` | 参数错误、文件读不到、CSV 解析失败、列名不存在、运算符不认识等；错误信息输出到 stderr |

## 作为库使用

在 MoonBit 项目里 `moon add ZhrZhr2022/mooncsv` 之后：

```moonbit nocheck
///|
test {
  let table = @mooncsv.parse_csv(
    "region,amount\nEast,10\nWest,20\nNorth,30\nEast,5\n",
  )
  let stats = @mooncsv.stats_for_column(table, 1)
  assert_eq(stats.mean, Some(16.25))
  let big = @mooncsv.filter_rows(table, [
    @mooncsv.FilterCond::new("amount", @mooncsv.FilterOp::Gt, value="9"),
  ])
  assert_eq(big.nrows(), 3)
  let sorted = @mooncsv.sort_rows(big, ["amount"], descending=true)
  assert_eq(sorted.rows[0][0], "North")
  let picked = @mooncsv.select_columns(sorted, ["amount", "region"])
  assert_eq(
    @mooncsv.to_csv(picked),
    "amount,region\n30,North\n20,West\n10,East\n",
  )
}
```

公开 API 一览（由 `moon info` 生成于 `pkg.generated.mbti`）：

- `parse_csv(text, delimiter?, has_header?) -> Table raise MooncsvError`，`to_csv(table, delimiter?, crlf?) -> String`
- `Table::{ nrows, ncols, column_index, column }`
- `infer_kind(values) -> ColumnKind`，`ColumnKind::{ label }`
- `stats_for_column(table, index) -> ColumnStats`，`column_stats(table, name) -> ColumnStats raise MooncsvError`
- `select_columns(table, columns) -> Table raise MooncsvError`，`drop_columns(table, columns) -> Table raise MooncsvError`，`resolve_column(table, spec) -> Int raise MooncsvError`
- `sort_rows(table, keys, descending?) -> Table raise MooncsvError`
- `filter_rows(table, conditions) -> Table raise MooncsvError`，`FilterCond::new(column, op, value?)`，`FilterOp::{ Eq, Ne, Gt, Ge, Lt, Le, Contains, StartsWith, EndsWith, IsEmpty, NotEmpty }`
- `format_number(value, digits?) -> String`
- 错误类型 `MooncsvError`：`EmptyInput`、`MalformedCsv(String)`、`UnknownColumn(String)`、`EmptyColumnList`、`NoColumnsLeft`、`NoConditions`

## 设计边界与非目标

- **只处理 UTF-8**：输入文件以 UTF-8 读取；开头的 BOM 会被剥掉，其它编码暂不支持。
- **整表读入内存**：面向中小文件，不做流式读取；超大文件（百万行以上）不在 v0.1 目标内。
- **只做 RFC 4180 语义**：引号内逗号、换行、`""` 转义由标准库解析；引号外的前导空格保留原样。
- **宽松的行宽处理**：短行补空串，长行把表头扩展到 `columnN`，不因行宽不一致直接报错。
- **不修改单元格内容**：只有表头会 `trim`；数据值原样保留，统计、排序、筛选时再按需去空白。
- **排序与筛选都是纯函数**：返回新 `Table`，不改动传入的表；排序稳定，筛选保持原行顺序。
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
├── sort.mbt                 # 多列排序
├── filter.mbt               # 条件筛选
├── csv_test.mbt             # 黑盒测试：解析与输出（14 个）
├── stats_test.mbt           # 黑盒测试：类型推断与统计（11 个）
├── select_test.mbt          # 黑盒测试：列选择（8 个）
├── sort_test.mbt            # 黑盒测试：排序（10 个）
├── filter_test.mbt          # 黑盒测试：筛选（11 个）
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
- [x] `sort`：`-k <col>`、`-r`、数字感知、空值靠后
- [x] `filter`：`-c <col> -eq/-ne/-gt/-lt/-contains/-empty <v>`，多条件 AND
- [ ] `convert`：CSV → JSON / JSONL / Markdown 表格
- [ ] `format`：终端对齐表格、改分隔符与换行
- [ ] 无文件参数时从 stdin 读取，支持管道

## 参考与许可

- 本项目以 [Apache License 2.0](LICENSE) 发布。
- 功能划分参考了 Python 的 [csvkit](https://csvkit.readthedocs.io/)（MIT）；本项目是独立的 MoonBit 实现，没有移植或复制其代码。
- CSV 解析使用 MoonBit 标准库的 `moonbitlang/core/encoding/csv`，文件读取使用 `moonbitlang/x/fs`。
