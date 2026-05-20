# viora

PDF embedding pipeline with background sync, ObjectBox storage, and real-time monitoring.

## Architecture

```text
lib/
  data/
	models/
	  embedding_response.dart
	  scanned_pdf.dart
	repositories/
	  pdf_embedding_repository_impl.dart
  domain/
	repositories/
	  pdf_embedding_repository.dart
  objectbox/
	entities.dart
	objectbox_service.dart
	objectbox_store.dart
  presentation/
	viewmodels/
	  pdf_sync_view_model.dart
  services/
	background_sync_worker.dart
	connectivity_monitor.dart
	embedding_api_service.dart
	embedding_sync_service.dart
	file_registry_manager.dart
	file_watcher_service.dart
	hash_util.dart
	lifecycle_manager.dart
	logging.dart
	pdf_scan_service.dart
	permission_helper.dart
	startup_manager.dart
	sync_queue_manager.dart
```

## Startup Flow

1. App start -> initialize ObjectBox
2. Request storage permissions
3. Scan PDFs (full on first launch, incremental on next launches)
4. Queue uploads and sync in batches of 5
5. Store embeddings in ObjectBox
6. Start real-time file watcher
7. Register background WorkManager task

## Background + Real-time Monitoring

- Foreground: `FileWatcherService` watches PDF directories with debounce.
- Background: `BackgroundSyncWorker` runs periodic scans and syncs.
- Queue: `PendingEmbeddingTask` tracks retries with exponential backoff.

## ObjectBox Models

- `EmbeddedPdfFile`: persisted embeddings and file metadata.
- `PendingEmbeddingTask`: sync queue and retry state.
- `FileRegistryEntry`: indexed file registry for incremental scans.

## Setup

### Dependencies

- `dio`, `permission_handler`, `path_provider`, `device_info_plus`
- `external_path`, `objectbox`, `objectbox_flutter_libs`
- `file_picker`, `path`, `crypto`, `workmanager`

### AndroidManifest permissions

Ensure these are present in `android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" />
<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="28" />
<uses-permission android:name="android.permission.MANAGE_EXTERNAL_STORAGE" />
<uses-permission android:name="android.permission.READ_MEDIA_DOCUMENTS" />
<uses-permission android:name="android.permission.WAKE_LOCK" />
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_DATA_SYNC" />
```

### Gradle notes

- `workmanager` and `objectbox_flutter_libs` rely on AndroidX and NDK.
- This project already uses Java 17 in `android/app/build.gradle.kts`.

### ObjectBox code generation

```bash
flutter pub run build_runner build --delete-conflicting-outputs
```

### Background sync

- WorkManager runs every 15 minutes when the device is online.
- Full scans are limited to once per 24 hours to detect deletions.
- Incremental scans use the last scan timestamp.

## Try It

```bash
flutter pub get
flutter run
```

## Testing

```bash
flutter test
```

