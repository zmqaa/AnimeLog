# 应用图标

`app_icon.png` 是来自 AnimeTrack 的 512 × 512 像素月夜海面图标，供两个平台生成启动图标。

运行 `./scripts/generate_app_icons.ps1` 可从本目录原图重新生成五种 Android 密度的传统图标和自适应前景，以及包含 16、24、32、48、64、128、256 像素图层的 Windows ICO。脚本只缩放、添加透明安全边距与转换文件格式，不重新绘制原图；Android 自适应背景沿用原图边缘的深蓝色 `#00031C`。

这些文件用于系统启动图标，无须作为 Flutter 页面运行时资源加入 pubspec。Android 的前景／背景定义在 `mipmap-anydpi-v26/ic_launcher.xml` 和 `values/ic_launcher_background.xml`；Windows 使用既有 `runner/resources/app_icon.ico` 资源位置。
