/// `<route> @ <form factor>` pairs that fail today, with why. Ratcheted: an
/// entry that starts passing fails the sweep until it is removed.
const smokeKnownFailures = <String, String>{
  'home @ phone portrait, text 1.3': _railCard,
  'home @ phone landscape, text 1.3': _railCard,
  'library @ phone portrait, text 1.3': _comfortableRow,
  'library @ phone landscape, text 1.3': _comfortableRow,
  'browse results @ phone portrait, text 1.3': _comfortableRow,
  'browse results @ phone landscape, text 1.3': _comfortableRow,
  'lists @ phone landscape, text 1.3': _comfortableRow,
};

const _railCard =
    'home_rail.dart _RailCard: its Column overflows the fixed 219px card by 8px';
const _comfortableRow =
    'entry_list_item_list_layouts.dart ComfortableListItem: the text Column '
    'overflows the fixed row height by 6px';
