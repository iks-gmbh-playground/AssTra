const textManageKnowledgeTitle = 'Manage Knowledge';
const textOverviewDescription = 'Choose Knowledge Field action:';

const textExportSubtitle = 'Export Knowledge Field';
const textExportSelection = 'Choose to export:';
const textDeleteSubtitle = 'Delete Knowledge Field';
const textDeleteSelection = 'Choose to delete:';
const textViewModifySubtitle= 'View / Modify';
const textViewModifySelection = 'Choose to view / modify:';

const textImportSubtitle = 'Import Knowledge Field';

const textImportCheckDataOf = 'Check import data of';
const textImportCheckReversedDataOf = 'Check reversed data of';
const textImportTooViewAssociations = 'Too few associations!';
const textImportFormatProblem = 'This import file has at least one format problem and cannot be used for import.';
const textImportFileTooLarge = 'This import file is too large and cannot be used for import.';
const textImportCannotAccessFile = 'Cannot access file!';
const textImportInvalidLine = 'Line <N> of this import file is no association: it needs a key and a value, separated by exactly one #.';
const textImportInvalidLinesMore = '(<N> more invalid lines)';
const textImportNamesInvalid = 'Area, key name and value name must not be empty and must not contain #.';
const textImportAmbiguousBothDirections = "The file contains both ambiguous keys and ambiguous values. This kind of data is not allowed. Example:\nThe key '<K>' has several values: '<KV>'.\nThe value '<V>' has several keys: '<VK>'.";
const textImportAmbiguousKeys = 'This import file has ambiguous keys, which can only be handled, when you allow AssTra to reverse the direction. Example:';
const textImportReverseButtonText = 'Reverse';

const textExportOkDialogTitle = "Export successful!";
const textExportOkDialogMessage = "Export file *<XY>* has been saved.";
const textDeleteQuestionDialogTitle = 'Really Delete?';
const textResetQuestionDialogTitle = 'Really Reset?';
const textResetQuestionDialogText = 'Do you want to delete all training results (<X> learning successes)?';
const textDeleteProblemDialogTitle = 'Deletion not allowed!';
const textDeleteProblemDialogMessage = 'There would be too few associations in this knowledge field.';
const textOverwriteQuestionDialogTitle = 'Overwrite?';
const textOverwriteQuestionDialogMessage = 'Do you want to replace the already existing association *<XY>*?';
const textOverwriteProblemDialogTitle = 'Overwrite not allowed!';
const textOverwriteProblemDialogMessage = 'There would be too few different values in this knowledge field.';

const textTypeLabel = 'Type:';

const textNewAssociation = 'Add new association for';
const textEditAssociation = 'Edit association of';
const textKeyValueInvalid = 'Key and value must not be empty and must not contain # or line breaks.';

const textDialogOverwriteTitle= 'Really Overwrite?';
const textDialogNewKnowledgeFieldOverwritten = 'The Knowledge Field *<XY>* already exists and its data will be overwritten.';
const textImportQuestionWithoutPlaceholder = 'A question has to show the key or the value where <> stands, e.g. "What is the capital of <>?"';
