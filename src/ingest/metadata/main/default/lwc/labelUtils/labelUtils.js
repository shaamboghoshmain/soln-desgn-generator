/**
 * @description Centralized utility for labels using Salesforce Custom Labels
 * @example import { VALIDATION_MESSAGES, ERROR_MESSAGES, INFO_MESSAGES } from 'c/labelUtils';
 */

// Import Custom Labels - Existing
import MandatoryFieldError from '@salesforce/label/c.MandatoryFieldError';
import InvalidFormat from '@salesforce/label/c.InvalidFormat';
import AccountRecordCreated from '@salesforce/label/c.AccountRecordCreated';
import DateFormatMMYYYY from '@salesforce/label/c.DateFormatMMYYYY';

// Import Custom Labels - New (Duplicate Error Messages)
import AccessDeniedRegisterPatients from '@salesforce/label/c.AccessDeniedRegisterPatients';
import PermissionVerificationError from '@salesforce/label/c.PermissionVerificationError';
import ChangesDiscarded from '@salesforce/label/c.ChangesDiscarded';
import SavePatientDetailsFailed from '@salesforce/label/c.SavePatientDetailsFailed';
import MedicareNumberLength from '@salesforce/label/c.MedicareNumberLength';
import MedicareIRNLength from '@salesforce/label/c.MedicareIRNLength';
import YearRangeError from '@salesforce/label/c.YearRangeError';
import DVACardTypeInvalid from '@salesforce/label/c.DVACardTypeInvalid';
import IHINumberLength from '@salesforce/label/c.IHINumberLength';
import UnknownIdentifierType from '@salesforce/label/c.UnknownIdentifierType';
import GenericValidationError from '@salesforce/label/c.GenericValidationError';
import SubTypeSelectionRequired from '@salesforce/label/c.SubTypeSelectionRequired';
import DuplicateMedicareRecordFoundError from '@salesforce/label/c.DuplicateMedicareRecordFoundError';
import DuplicateDVARecordFoundError from '@salesforce/label/c.DuplicateDVARecordFoundError';
import DuplicateIHIRecordFoundError from '@salesforce/label/c.DuplicateIHIRecordFoundError';
import DuplicateMedicareErrMsg from '@salesforce/label/c.DuplicateMedicareErrMsg';
import DuplicateIHIErrMsg from '@salesforce/label/c.DuplicateIHIErrMsg';
import DuplicateDVAErrMsg from '@salesforce/label/c.DuplicateDVAErrMsg';

// Import Custom Labels - IHI Verification Messages
import IHIVerified from '@salesforce/label/c.IHIVerified';
import IHINotVerifiedMsg from '@salesforce/label/c.IHINotVerifiedMsg';
import HasBeenVerifiedMsg from '@salesforce/label/c.HasBeenVerifiedMsg';
import InsufficientDetailsForIHI from '@salesforce/label/c.InsufficientDetailsForIHI';

// Import Custom Labels - Reverification Messages
import MedicareReverificationMsg from '@salesforce/label/c.MedicareReverificationMsg';

// Import Custom Labels - Manage Identifiers Error Messages
import FailedToLoadIdentifierConfigurations from '@salesforce/label/c.FailedToLoadIdentifierConfigurations';
import PleaseEnterIdentifierDetailsToVerify from '@salesforce/label/c.PleaseEnterIdentifierDetailsToVerify';
import FailedToLoadIdentifiers from '@salesforce/label/c.FailedToLoadIdentifiers';
import PleaseCheckInformationReturned from '@salesforce/label/c.PleaseCheckInformationReturned';
import UnknownError from '@salesforce/label/c.UnknownError';
import VerificationFailed from '@salesforce/label/c.VerificationFailed';
import VerificationSuccessful from '@salesforce/label/c.VerificationSuccessful';
import UpdateRecord from '@salesforce/label/c.UpdateRecord';
import UnknownMessage from '@salesforce/label/c.UnknownMessage';
import MedicareFieldsRequiredWhenProvided from '@salesforce/label/c.MedicareFieldsRequiredWhenProvided';
import DVATypeMustBeSelected from '@salesforce/label/c.DVATypeMustBeSelected';
import DVANumberRequiredWhenProvided from '@salesforce/label/c.DVANumberRequiredWhenProvided';
import IHIMustStartWith800360 from '@salesforce/label/c.IHIMustStartWith800360';
import InvalidIHINumberChecksum from '@salesforce/label/c.InvalidIHINumberChecksum';
import DemographicsInformationIncomplete from '@salesforce/label/c.DemographicsInformationIncomplete';
import DemographicsMustBeEnteredBeforeAdding from '@salesforce/label/c.DemographicsMustBeEnteredBeforeAdding';

// Import Custom Labels - Patient Registration Messages
import UnableToDisplayDuplicateRecords from '@salesforce/label/c.UnableToDisplayDuplicateRecords';
import InvalidEventDataReceived from '@salesforce/label/c.InvalidEventDataReceived';
import NoSuggestionDataAvailableToUpdate from '@salesforce/label/c.NoSuggestionDataAvailableToUpdate';
import UnableToFindIdentifiersComponent from '@salesforce/label/c.UnableToFindIdentifiersComponent';
import UnableToUpdatePatientDetails from '@salesforce/label/c.UnableToUpdatePatientDetails';
import PleaseFixIdentifierValidationErrorsBeforeSaving from '@salesforce/label/c.PleaseFixIdentifierValidationErrorsBeforeSaving';
import NoDataToSavePleaseFillInFormFields from '@salesforce/label/c.NoDataToSavePleaseFillInFormFields';
import UnableToPrepareFormDataForSave from '@salesforce/label/c.UnableToPrepareFormDataForSave';
import AnErrorOccurredWhileSaving from '@salesforce/label/c.AnErrorOccurredWhileSaving';
import PatientSavedButIdentifiersFailedToSave from '@salesforce/label/c.PatientSavedButIdentifiersFailedToSave';
import PatientSavedSuccessfullyPleaseNavigateManually from '@salesforce/label/c.PatientSavedSuccessfullyPleaseNavigateManually';
import PleaseCloseTabManuallyOrNavigateUsingApp from '@salesforce/label/c.PleaseCloseTabManuallyOrNavigateUsingApp';

// Export organized label groups
export const VALIDATION_MESSAGES = {
    MANDATORY_FIELD_ERROR: MandatoryFieldError,
    INVALID_FORMAT: InvalidFormat,
    DATE_FORMAT_MMYYYY: DateFormatMMYYYY,
    MEDICARE_NUMBER_LENGTH: MedicareNumberLength,
    MEDICARE_IRN_LENGTH: MedicareIRNLength,
    DVA_CARD_TYPE_INVALID: DVACardTypeInvalid,
    IHI_NUMBER_LENGTH: IHINumberLength,
    YEAR_RANGE_ERROR: YearRangeError,
    UNKNOWN_IDENTIFIER_TYPE: UnknownIdentifierType,
    GENERIC_VALIDATION_ERROR: GenericValidationError,
    SUBTYPE_SELECTION_REQUIRED: SubTypeSelectionRequired,
    INSUFFICIENT_DETAILS_FOR_IHI: InsufficientDetailsForIHI
};

export const ERROR_MESSAGES = {
    ACCESS_DENIED_REGISTER_PATIENTS: AccessDeniedRegisterPatients,
    PERMISSION_VERIFICATION_ERROR: PermissionVerificationError,
    SAVE_PATIENT_DETAILS_FAILED: SavePatientDetailsFailed,
    DUPLICATE_MEDICARE_RECORD_FOUND_ERROR: DuplicateMedicareRecordFoundError,
    DUPLICATE_DVA_RECORD_FOUND_ERROR: DuplicateDVARecordFoundError,
    DUPLICATE_IHI_RECORD_FOUND_ERROR: DuplicateIHIRecordFoundError,
    DUPLICATE_MEDICARE_ERROR_MSG: DuplicateMedicareErrMsg,
    DUPLICATE_IHI_ERROR_MSG: DuplicateIHIErrMsg,
    DUPLICATE_DVA_ERROR_MSG: DuplicateDVAErrMsg
};

export const INFO_MESSAGES = {
    CHANGES_DISCARDED: ChangesDiscarded,
    IHI_NOT_VERIFIED_MSG: IHINotVerifiedMsg,
    HAS_BEEN_VERIFIED_MSG: HasBeenVerifiedMsg,
    MEDICARE_REVERIFICATION_MSG: MedicareReverificationMsg
};

export const SUCCESS_MESSAGES = {
    ACCOUNT_RECORD_CREATED: AccountRecordCreated,
    IHI_VERIFIED: IHIVerified
};

export const MANAGE_IDENTIFIER_MESSAGES = {
    FAILED_TO_LOAD_IDENTIFIER_CONFIGURATIONS: FailedToLoadIdentifierConfigurations,
    PLEASE_ENTER_IDENTIFIER_DETAILS_TO_VERIFY: PleaseEnterIdentifierDetailsToVerify,
    FAILED_TO_LOAD_IDENTIFIERS: FailedToLoadIdentifiers,
    PLEASE_CHECK_INFORMATION_RETURNED: PleaseCheckInformationReturned,
    UNKNOWN_ERROR: UnknownError,
    VERIFICATION_FAILED: VerificationFailed,
    VERIFICATION_SUCCESSFUL: VerificationSuccessful,
    UPDATE_RECORD: UpdateRecord,
    UNKNOWN_MESSAGE: UnknownMessage,
    MEDICARE_FIELDS_REQUIRED_WHEN_PROVIDED: MedicareFieldsRequiredWhenProvided,
    DVA_TYPE_MUST_BE_SELECTED: DVATypeMustBeSelected,
    DVA_NUMBER_REQUIRED_WHEN_PROVIDED: DVANumberRequiredWhenProvided,
    IHI_MUST_START_WITH_800360: IHIMustStartWith800360,
    INVALID_IHI_NUMBER_CHECKSUM: InvalidIHINumberChecksum,
    DEMOGRAPHICS_INFORMATION_INCOMPLETE: DemographicsInformationIncomplete,
    DEMOGRAPHICS_MUST_BE_ENTERED_BEFORE_ADDING: DemographicsMustBeEnteredBeforeAdding
};

export const PATIENT_REGISTRATION_MESSAGES = {
    UNABLE_TO_DISPLAY_DUPLICATE_RECORDS: UnableToDisplayDuplicateRecords,
    INVALID_EVENT_DATA_RECEIVED: InvalidEventDataReceived,
    NO_SUGGESTION_DATA_AVAILABLE_TO_UPDATE: NoSuggestionDataAvailableToUpdate,
    UNABLE_TO_FIND_IDENTIFIERS_COMPONENT: UnableToFindIdentifiersComponent,
    UNABLE_TO_UPDATE_PATIENT_DETAILS: UnableToUpdatePatientDetails,
    PLEASE_FIX_IDENTIFIER_VALIDATION_ERRORS_BEFORE_SAVING: PleaseFixIdentifierValidationErrorsBeforeSaving,
    NO_DATA_TO_SAVE_PLEASE_FILL_IN_FORM_FIELDS: NoDataToSavePleaseFillInFormFields,
    UNABLE_TO_PREPARE_FORM_DATA_FOR_SAVE: UnableToPrepareFormDataForSave,
    AN_ERROR_OCCURRED_WHILE_SAVING: AnErrorOccurredWhileSaving,
    PATIENT_SAVED_BUT_IDENTIFIERS_FAILED_TO_SAVE: PatientSavedButIdentifiersFailedToSave,
    PATIENT_SAVED_SUCCESSFULLY_PLEASE_NAVIGATE_MANUALLY: PatientSavedSuccessfullyPleaseNavigateManually,
    PLEASE_CLOSE_TAB_MANUALLY_OR_NAVIGATE_USING_APP: PleaseCloseTabManuallyOrNavigateUsingApp
};

// Helper function to get validation error message
export function getValidationMessage(errorKey) {
    const messages = {
        MANDATORY_FIELD_ERROR: MandatoryFieldError,
        INVALID_FORMAT: InvalidFormat,
        DATE_FORMAT_MMYYYY: DateFormatMMYYYY,
        MEDICARE_NUMBER_LENGTH: MedicareNumberLength,
        MEDICARE_IRN_LENGTH: MedicareIRNLength,
        DVA_CARD_TYPE_INVALID: DVACardTypeInvalid,
        IHI_NUMBER_LENGTH: IHINumberLength
    };
    return messages[errorKey] || 'Validation error occurred';
}

// Helper function to format error message with field name
export function formatErrorMessage(message, fieldName) {
    return fieldName ? `${fieldName}: ${message}` : message;
}