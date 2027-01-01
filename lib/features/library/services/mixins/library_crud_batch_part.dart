part of 'library_crud_mixin.dart';

Future<void> _createLibraryEntryImpl(
  LibraryCrudMixin self,
  String seriesId,
  String state,
) async {
  self.logger.info('Creating library entry for $seriesId with state: $state');
  final url = Uri.parse('${LibraryConstants.baseUrl}/$seriesId');
  try {
    final response = await self._sendAuthorized(
      'Create entry',
      (client, headers) => client.post(
        url,
        headers: headers,
        body: jsonEncode({'state': state}),
      ),
    );

    if (response.statusCode == 201) {
      self.logger.info(
        'Successfully created library entry for $seriesId. Syncing local DB...',
      );
      // The entry exists now; reporting a failed sync as a failed create would invite a retry.
      try {
        await self.syncLibrary();
      } catch (e) {
        self.logger.warning('Sync after creating $seriesId failed: $e');
      }
    } else {
      self.logger.severe(
        'Failed to create library entry for $seriesId. Status: ${response.statusCode}',
      );
      throw ApiException(
        message: 'Failed to create library entry',
        statusCode: response.statusCode,
        responseBody: response.body,
        code: 'CREATE_ENTRY_FAILED',
      );
    }
  } catch (e, st) {
    self._rethrowAsAppException(e, st, seriesId, 'create library entry');
  }
}

Future<void> _deleteEntryImpl(LibraryCrudMixin self, String seriesId) async {
  self.logger.info('Deleting library entry for $seriesId');
  final url = Uri.parse('${LibraryConstants.baseUrl}/$seriesId');
  try {
    final response = await self._sendAuthorized(
      'Delete entry',
      (client, headers) => client.delete(url, headers: headers),
      json: false,
    );

    if (response.statusCode == 200 || response.statusCode == 404) {
      self.logger.info(
        'Entry $seriesId deleted from server (or already gone). Updating DB...',
      );
      await self.database.transaction(() async {
        await self.database.libraryEntriesDao.deleteEntry(seriesId);
        await self.database.libraryListsDao.removeSeries([seriesId]);
        await self.database.unsentEditsDao.removeSeries([seriesId]);
      });
    } else {
      self.logger.severe(
        'Failed to delete entry for $seriesId. Status: ${response.statusCode}',
      );
      throw ApiException(
        message: 'Failed to delete library entry',
        statusCode: response.statusCode,
        responseBody: response.body,
        code: 'DELETE_ENTRY_FAILED',
      );
    }
  } catch (e, st) {
    self._rethrowAsAppException(e, st, seriesId, 'delete library entry');
  }
}

Future<void> _clearLibraryImpl(LibraryCrudMixin self) async {
  self.logger.info('User requested full library clear');
  self.setIsSyncCancelled(true);
  self.resetInitialSyncTask();
  // The invalidated sync loop leaves isSyncing set, which would refuse the next sync.
  self.syncStatus.value = self.syncStatus.value.copyWith(
    isSyncing: false,
    clearError: true,
  );
  try {
    await self.database.transaction(() async {
      await self.database.libraryEntriesDao.deleteAllEntries();
      await self.database.libraryListsDao.clearAll();
    });
    self.logger.info('Local library database cleared');
  } catch (e, st) {
    self.logger.severe('Failed to clear library', e, st);
    rethrow;
  } finally {
    // Without a cursor the next sync scans from the start and prunes whatever a failed clear left.
    await clearLibrarySyncPrefs();
    self.logger.info('Library sync preferences reset');
  }
}
