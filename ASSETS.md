# KYSX Simulator Assets

这个仓库使用“轻仓 + 资源包”方案。

## 不直接进入 Git 的大资源

- `Songti.ttc`
- `assets/mount_hood_south_usgs.pdf`
- `fonts/noto-sc/*.otf`

## 为什么

- 首次 clone 更快
- GitHub 推送更稳定
- 新电脑拉取代码更轻

## 如何恢复

拿到资源包后执行：

```sh
./scripts/fetch-assets.sh /path/to/kysx-simulator-assets.tar.gz
```

## 如何重新生成

```sh
./scripts/create-assets-bundle.sh
```
