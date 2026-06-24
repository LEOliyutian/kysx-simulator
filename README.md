# KYSX Simulator

`kysx-simulator` 是 KYSX 项目的 Godot 模拟器仓库。

它负责承载：

- Godot 工程文件
- 模拟器场景与脚本
- 运行所需的核心静态资源
- Web 导出相关配置

它不负责：

- 前端主站代码
- 后端业务代码
- 设计参考素材仓

## 目录角色

```text
kysx-simulator/
  scenes/             Godot 场景
  scripts/            GDScript 逻辑
  assets/             运行时资源
  fonts/              字体资源
  project.godot       Godot 工程入口
  export_presets.cfg  导出配置
```

## 与其他仓库的关系

- `kysx-front`
  - 网站前端代码
- `kysx-backend`
  - 后端与管理端代码
- `kysx-brain`
  - 项目知识与设计背景
- `kysx-design-system`
  - 设计规则与执行约束
- `kysx-simulator`
  - 独立模拟器工程

## Git 约定

建议提交：

- `project.godot`
- `export_presets.cfg`
- `scenes/`
- `scripts/`
- 必需的小体积 `assets/`

不建议提交：

- `.godot/` 自动生成缓存
- 临时导出文件
- 可重复生成的导入缓存
- 字体压缩包或重复字体副本

## 轻仓模式

这个仓库默认采用“轻仓 + 资源包”方案。

Git 仓库保留：

- Godot 源码
- 场景与脚本
- 小体积运行资源
- 下载脚本与资源说明

大资源不直接进入 Git：

- `Songti.ttc`
- `fonts/noto-sc/*.otf`
- `assets/mount_hood_south_usgs.pdf`

这些文件通过资源包恢复。

## 资源恢复

首次在新电脑拉取后，执行：

```sh
./scripts/fetch-assets.sh /path/to/kysx-simulator-assets.tar.gz
```

如果你要重新生成资源包，执行：

```sh
./scripts/create-assets-bundle.sh
```
