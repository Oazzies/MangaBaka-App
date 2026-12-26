/// `<route> @ <form factor>` pairs that fail today, with why. Ratcheted: an
/// entry that starts passing fails the sweep until it is removed.
const smokeKnownFailures = <String, String>{
  'library @ phone portrait, text 1.3': _comfortableRow,
  'library @ phone landscape, text 1.3': _comfortableRow,
  'browse results @ phone portrait, text 1.3': _comfortableRow,
  'browse results @ phone landscape, text 1.3': _comfortableRow,
};

const _comfortableRow =
    'entry_list_item_list_layouts.dart ComfortableListItem: the text Column '
    'overflows the fixed row height by 6px';
