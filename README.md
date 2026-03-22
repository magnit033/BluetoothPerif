# BluetoothPerif iOS App

Минимальное iOS-приложение (SwiftUI), работающее как BLE-периферия:
- публикует BLE service + characteristic;
- запускает advertising;
- поддерживает работу в фоне через `bluetooth-peripheral`;
- включает state restoration (`CBPeripheralManagerOptionRestoreIdentifierKey`) для максимальной устойчивости после системной выгрузки.

## Важно про "работу в фоне после длительной неактивности"

На iOS невозможно гарантировать бесконечную работу после **force quit** пользователем или при жёстких системных ограничениях.
Реально достижимая схема:

1. `UIBackgroundModes` содержит `bluetooth-peripheral`.
2. Используется `CBPeripheralManager` с restoration identifier.
3. При событиях BLE система может восстановить приложение и вызвать `willRestoreState`.

Это максимально корректная архитектура в рамках ограничений iOS.

## Как запустить

1. Откройте `BluetoothPerif.xcodeproj` в Xcode (на macOS).
2. Выберите реальное iOS-устройство (Simulator не поддерживает peripheral mode CoreBluetooth).
3. Укажите ваш Team в Signing & Capabilities.
4. Запустите приложение, дайте разрешение Bluetooth.
5. Оставьте приложение в фоне: advertising продолжится с системными ограничениями iOS background BLE.
