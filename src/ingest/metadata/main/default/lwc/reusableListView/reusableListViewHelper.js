// Utility helpers for reusableListView

export function toFlatKey(path) {
  return (path || '').replace(/\./g, '__');
}

export function getValueByPath(record, path) {
  if (!record || !path) return undefined;
  
  // Handle relationship fields (e.g., "ParentRecord.Name")
  if (path.indexOf('.') !== -1) {
    const pathParts = path.split('.');
    let current = record;
    for (const key of pathParts) {
      if (!current || typeof current !== 'object') return undefined;
      // Try exact match first
      if (current[key] !== undefined) {
        current = current[key];
        continue;
      }
      // Try case-insensitive match
      const currentKeys = Object.keys(current);
      const matchingKey = currentKeys.find(k => k.toLowerCase() === key.toLowerCase());
      if (matchingKey) {
        current = current[matchingKey];
        continue;
      }
      // Namespace-aware fallback for custom fields/relationships within dotted paths
      if (key.endsWith('__c') || key.endsWith('__r')) {
        const namespacePrefixes = ['th_dev__', 'th__'];
        // Try prefixed variants first
        let found = false;
        for (const prefix of namespacePrefixes) {
          const prefixedKey = prefix + key;
          if (current[prefixedKey] !== undefined) {
            current = current[prefixedKey];
            found = true;
            break;
          }
          const ciPrefixed = currentKeys.find(k => k.toLowerCase() === prefixedKey.toLowerCase());
          if (ciPrefixed) {
            current = current[ciPrefixed];
            found = true;
            break;
          }
        }
        if (found) {
          continue;
        }
        // Try suffix match (e.g., SomeNs__Rel__r matches Rel__r)
        const suffix = key.toLowerCase();
        const suffixMatch = currentKeys.find(k => k.toLowerCase().endsWith(suffix) && k.toLowerCase() !== suffix);
        if (suffixMatch) {
          current = current[suffixMatch];
          continue;
        }
      }
      return undefined;
    }
    return current;
  }
  
  // Direct field access
  if (record[path] !== undefined) {
    return record[path];
  }
  
  // Try case-insensitive match
  const recordKeys = Object.keys(record);
  const matchingKey = recordKeys.find(key => key.toLowerCase() === path.toLowerCase());
  if (matchingKey) {
    return record[matchingKey];
  }
  
  // Try namespace variations for custom fields (e.g., RANumber__c -> th_dev__RANumber__c)
  if (path.endsWith('__c') || path.endsWith('__r')) {
    const namespacePrefixes = ['th_dev__', 'th__'];
    for (const prefix of namespacePrefixes) {
      const prefixedPath = prefix + path;
      if (record[prefixedPath] !== undefined) {
        return record[prefixedPath];
      }
      const matchingKey = recordKeys.find(key => key.toLowerCase() === prefixedPath.toLowerCase());
      if (matchingKey) {
        return record[matchingKey];
      }
    }
    // Try suffix match - find field ending with the same suffix
    const suffix = path.toLowerCase();
    const suffixMatch = recordKeys.find(key => 
      key.toLowerCase().endsWith(suffix) && key.toLowerCase() !== suffix
    );
    if (suffixMatch) {
      return record[suffixMatch];
    }
  }
  
  return undefined;
}

export function _cleanFieldApiName(fieldApiName) {
  if (!fieldApiName) return '';
  let cleanField = fieldApiName;
  const doubleUnderscoreIndex = cleanField.indexOf('__');
  if (doubleUnderscoreIndex !== -1) {
    cleanField = cleanField.substring(doubleUnderscoreIndex + 2);
  }
  cleanField = cleanField.replace(/__c$/i, '');
  cleanField = cleanField.replace(/_/g, ' ');
  return cleanField;
}

export function _capitalizeWords(str) {
  return (str || '')
    .toLowerCase()
    .split(' ')
    .map(word => (word ? word.charAt(0).toUpperCase() + word.slice(1) : ''))
    .join(' ');
}

// Formats a date-like value into DD-MMM-YYYY (e.g., 04-Dec-2025)
export function formatDateDDMMMYYYY(value) {
  if (!value) return '';
  let year;
  let monthIndex;
  let day;
  if (typeof value === 'string') {
    const ymdMatch = value.match(/^(\d{4})-(\d{2})-(\d{2})/);
    if (ymdMatch) {
      year = parseInt(ymdMatch[1], 10);
      monthIndex = parseInt(ymdMatch[2], 10) - 1;
      day = parseInt(ymdMatch[3], 10);
    } else {
      const d = new Date(value);
      if (isNaN(d.getTime())) return '';
      year = d.getFullYear();
      monthIndex = d.getMonth();
      day = d.getDate();
    }
  } else if (value instanceof Date) {
    year = value.getFullYear();
    monthIndex = value.getMonth();
    day = value.getDate();
  } else if (typeof value === 'number') {
    const d = new Date(value);
    if (isNaN(d.getTime())) return '';
    year = d.getFullYear();
    monthIndex = d.getMonth();
    day = d.getDate();
  } else {
    const d = new Date(value);
    if (isNaN(d.getTime())) return '';
    year = d.getFullYear();
    monthIndex = d.getMonth();
    day = d.getDate();
  }
  const dd = String(day).padStart(2, '0');
  const mm = String(monthIndex + 1).padStart(2, '0');
  return `${dd}/${mm}/${year}`;
}

export function getCleanRelationshipLabel(fieldName) {
  if (!fieldName || fieldName.indexOf('.') === -1) {
    return fieldName || '';
  }
  const relationshipPrefix = fieldName.substring(0, fieldName.indexOf('.'));
  const fieldPart = fieldName.substring(fieldName.indexOf('.') + 1);
  const cleanPrefix = relationshipPrefix.replace(/__r$/i, '');
  const capitalizedPrefix = _capitalizeWords(cleanPrefix);
  const cleanedField = _cleanFieldApiName(fieldPart);
  const capitalizedField = _capitalizeWords(cleanedField);
  return `${capitalizedPrefix} ${capitalizedField}`;
}

export function resolveRelatedObjectApi(relationshipName) {
  if (!relationshipName) return null;
  if (relationshipName === 'Owner' || relationshipName === 'CreatedBy' || relationshipName === 'LastModifiedBy') {
    return 'User';
  }
  if (/__r$/i.test(relationshipName)) {
    return relationshipName.replace(/__r$/i, '__c');
  }
  return relationshipName;
}

export function getColumnType(fieldInfo) {
  const typeMap = {
    Currency: 'currency',
    Date: 'date',
    DateTime: 'date',
    Email: 'email',
    Phone: 'phone',
    Url: 'url',
    Boolean: 'boolean',
    Double: 'number',
    Int: 'number',
    Percent: 'percent'
  };
  return typeMap[fieldInfo?.dataType] || 'text';
}

export async function getFieldMetadata(objectApiName, cache, apexGetObjectFieldMetadata) {
  if (!objectApiName) return {};
  if (cache && cache[objectApiName]) {
    return cache[objectApiName];
  }
  const result = await apexGetObjectFieldMetadata({ objectApiName });
  // Clone into a plain, extensible object to avoid mutating a proxied/immutable object from Apex
  const cloned = result ? { ...result } : {};
  if (cache) cache[objectApiName] = cloned;
  return cloned;
}

export async function resolveRelationshipLabel(fieldPath, fallback, cache, apexGetObjectFieldMetadata) { 
    const segments = (fieldPath || '').split('.');
    if (segments.length < 2) return fallback || fieldPath;
    const relationshipName = segments[0];
    const targetField = segments[segments.length - 1];
    const relatedObjectApi = resolveRelatedObjectApi(relationshipName);
    if (!relatedObjectApi) return fallback || fieldPath;
    const metadata = await getFieldMetadata(relatedObjectApi, cache, apexGetObjectFieldMetadata);
    if (!metadata) return fallback || fieldPath;
    let info = metadata[targetField];
    if (!info) {
      const key = Object.keys(metadata).find(k => k.toLowerCase() === targetField.toLowerCase());
      info = key ? metadata[key] : undefined;
    }
    return (info && info.label) ? info.label : (targetField === 'Name' ? 'Name' : fallback || fieldPath);  
}

// Ensure a relationship field label is cached using Apex getFieldLabel
// onCached is an optional callback invoked after cache is updated (e.g., to trigger rerender)
export function ensureFilterFieldLabel(fieldPath, sourceObjectApiName, cache, apexGetFieldLabel, onCached) {  
    const fp = String(fieldPath || '').trim();
    if (!fp || fp.indexOf('.') === -1 || !sourceObjectApiName) return;
    const cached = cache
      && cache[sourceObjectApiName]
      && cache[sourceObjectApiName][fp]
      && cache[sourceObjectApiName][fp].label;
    if (cached) return;
    if (typeof apexGetFieldLabel !== 'function') return;
    apexGetFieldLabel({ objectApiName: sourceObjectApiName, fieldPath: fp })
      .then((label) => {
        if (!label) return;
        if (!cache[sourceObjectApiName]) {
          cache[sourceObjectApiName] = {};
        }
        if (!cache[sourceObjectApiName][fp]) {
          cache[sourceObjectApiName][fp] = {};
        }
        cache[sourceObjectApiName][fp].label = label;
        if (typeof onCached === 'function') onCached();
      })
      .catch(() => {});  
}

export async function getFieldLabel(fieldName, objectInfoFields, cache, sourceObjectApiName, apexGetFieldLabel) {
  if (!fieldName) return '';
  
  const isRelationshipField = fieldName.indexOf('.') !== -1;
  
  // Always use Apex method to get field label from org (primary source)
  if (apexGetFieldLabel && sourceObjectApiName) {    
      const label = await apexGetFieldLabel({ objectApiName: sourceObjectApiName, fieldPath: fieldName });
      // For relationship fields, ONLY use Apex label (no fallbacks to derived labels)
      if (isRelationshipField) {
        // If Apex returned a label (even if same as fieldName), use it
        // This ensures we use the relationship field's label from org
        if (label) {
          // Cache the result for future use
          if (cache && sourceObjectApiName) {
            if (!cache[sourceObjectApiName]) { cache[sourceObjectApiName] = {}; }
            if (!cache[sourceObjectApiName][fieldName]) { cache[sourceObjectApiName][fieldName] = {}; }
            cache[sourceObjectApiName][fieldName].label = label;
          }
          return label;
        }
        // If Apex couldn't find relationship field, return fieldName (don't use derived labels)
        return fieldName;
      }
      
      // For direct fields: If Apex returns a label different from fieldPath, it found a proper org label - use it
      if (label && label !== fieldName) {
        // Cache the result for future use
        if (cache && sourceObjectApiName) {
          if (!cache[sourceObjectApiName]) { cache[sourceObjectApiName] = {}; }
          if (!cache[sourceObjectApiName][fieldName]) { cache[sourceObjectApiName][fieldName] = {}; }
          cache[sourceObjectApiName][fieldName].label = label;
        }
        return label;
      }   
  }
  
  // For relationship fields, don't use fallbacks - return fieldName if Apex didn't provide label
  if (isRelationshipField) {
    // Check cache first (from previous Apex calls)
    const cachedMeta = cache && cache[sourceObjectApiName] && cache[sourceObjectApiName][fieldName];
    if (cachedMeta && cachedMeta.label) return cachedMeta.label;
    // No fallback to derived labels - return fieldName
    return fieldName;
  }
  
  // Fallback to cached metadata (from previous Apex calls) - for direct fields only
  const cachedMeta = cache && cache[sourceObjectApiName] && cache[sourceObjectApiName][fieldName];
  if (cachedMeta && cachedMeta.label) return cachedMeta.label;
  
  // Fallback to UI API field info (for direct fields only)
  const uiFieldInfo = objectInfoFields && objectInfoFields[fieldName];
  if (uiFieldInfo && uiFieldInfo.label) return uiFieldInfo.label;
  
  // Last resort: return field name
  return fieldName;
}

// Synchronous version for computed properties (uses cache only)
export function getFieldLabelSync(fieldName, objectInfoFields, cache, sourceObjectApiName) {
  if (!fieldName) return '';
  const isRelationshipField = fieldName.indexOf('.') !== -1;
  // For relationship fields, ONLY use cached metadata (from Apex calls)
  // Never use derived labels
  if (isRelationshipField) {
    const cachedMeta = cache && cache[sourceObjectApiName] && cache[sourceObjectApiName][fieldName];
    if (cachedMeta && cachedMeta.label) return cachedMeta.label;
    // Return fieldName if no cached label (don't use derived labels)
    return fieldName;
  }
  
  // For direct fields: Use UI API field info
  const uiFieldInfo = objectInfoFields && objectInfoFields[fieldName];
  if (uiFieldInfo && uiFieldInfo.label) return uiFieldInfo.label;
  
  // Use cached metadata
  const cachedMeta = cache && cache[sourceObjectApiName] && cache[sourceObjectApiName][fieldName];
  if (cachedMeta && cachedMeta.label) return cachedMeta.label;
  // Last resort: return field name
  return fieldName;
}

export async function buildColumns({ fieldsToDisplay, objectInfoFields, sourceObjectApiName, actionItems, cache, apexGetObjectFieldMetadata, apexGetFieldLabel, getFieldTypeFn }) {
  const baseMetadata = objectInfoFields ? null : await getFieldMetadata(sourceObjectApiName, cache, apexGetObjectFieldMetadata);
  const columns = [];
  const fieldsArray = Array.isArray(fieldsToDisplay)
    ? fieldsToDisplay
    : String(fieldsToDisplay || '')
        .split(',')
        .map(f => String(f).trim())
        .filter(Boolean);
  const filteredFields = fieldsArray.filter(f => f && f !== 'Id');
  
  for (const field of filteredFields) {
    const originalPath = field;
    const flatFieldName = toFlatKey(originalPath);
    const isRelationship = originalPath.indexOf('.') !== -1;
    const isRelationshipName = isRelationship && /\.name$/i.test(originalPath);
    
    // For relationship fields, get the relationship field name (e.g., "ParentRecord" from "ParentRecord.Name")
    let relationshipFieldName = null;
    if (isRelationship) {
      relationshipFieldName = originalPath.substring(0, originalPath.indexOf('.'));
    }
    
    // Get field info for type determination
    // For relationship fields, check the relationship field itself (not the full path)
    let fieldInfo;
    const fieldToCheck = relationshipFieldName || originalPath;
    
    if (objectInfoFields) {
      // Check relationship field if it's a relationship path
      fieldInfo = objectInfoFields[fieldToCheck];
      if (!fieldInfo) {
        const ciKey = Object.keys(objectInfoFields).find(k => k.toLowerCase() === String(fieldToCheck).toLowerCase());
        fieldInfo = ciKey ? objectInfoFields[ciKey] : undefined;
      }
    } else if (baseMetadata) {
      fieldInfo = baseMetadata[fieldToCheck];
      if (!fieldInfo) {
        const ciKey = Object.keys(baseMetadata).find(k => k.toLowerCase() === String(fieldToCheck).toLowerCase());
        fieldInfo = ciKey ? baseMetadata[ciKey] : undefined;
      }
    }
    
    // Check if it's a relationship field type (REFERENCE)
    // UI API uses 'dataType', Apex metadata uses 'type'
   // const isRelationshipFieldType = fieldInfo && (fieldInfo.dataType === 'Reference' || fieldInfo.type === 'REFERENCE');
    // Get label from Apex - for relationship fields, Apex returns the relationship field's label
    const label = await getFieldLabel(originalPath, objectInfoFields, cache, sourceObjectApiName, apexGetFieldLabel);
    // Determine column type
    const type = fieldInfo ? getColumnType(fieldInfo) : (getFieldTypeFn ? getFieldTypeFn(originalPath) : 'text');
    // Handle Name field - create URL column
    if (originalPath === 'Name') {
      columns.push({
        label,
        fieldName: 'recordUrl',
        sortable: true,
        type: 'url',
        typeAttributes: { label: { fieldName: 'Name' }, target: '_self' },
        cellAttributes: { title: { fieldName: 'Name' } },
        originalFieldPath: originalPath,
        flatFieldName,
        ariaLabel: { fieldName: 'Name' }
      });
      continue;
    }
    
    // Handle relationship Name fields - create URL column
    if (isRelationshipName) {
      const relationshipPrefix = originalPath.substring(0, originalPath.lastIndexOf('.'));
      const urlKey = toFlatKey(`${relationshipPrefix}.__url`);
      columns.push({
        label,
        fieldName: urlKey,
        sortable: true,
        type: 'url',
        typeAttributes: { label: { fieldName: flatFieldName }, target: '_self' },
        cellAttributes: { title: { fieldName: flatFieldName } },
        ariaLabel: { fieldName: flatFieldName },
        originalFieldPath: originalPath,
        flatFieldName
      });
      continue;
    }
    
    // Regular field column
    const isDate = type === 'date';
    columns.push({
      label,
      fieldName: flatFieldName,
      sortable: true,
      type: isDate ? 'text' : type,
      originalFieldPath: originalPath,
      flatFieldName,
      isDate
    });   
  }  
  if (actionItems && actionItems.length > 0) {
    columns.push({
      label: '',
      type: 'action',
      sortable: false,
      initialWidth: 140,
      typeAttributes: { rowActions: actionItems.map(a => ({ label: a.label, name: a.value })) }
    });   
  }  
  return columns;
}
// Additional helpers extracted from component to reduce file size and enforce lint rules
export function getSearchableFieldsFromFields(fieldsToDisplay) {
  const list = Array.isArray(fieldsToDisplay) ? fieldsToDisplay : [];
  return list.filter(f => f && f !== 'Id').join(',');
}

export function buildWhereClauseWithRecordType(baseWhere, recordTypeId) {
  const trimmed = String(baseWhere || '').trim();
  const rt = String(recordTypeId || '').trim();
  if (!rt) return trimmed || null;
  const rtCond = `RecordTypeId = '${rt}'`;
  if (!trimmed) return rtCond;
  return `(${trimmed}) AND ${rtCond}`;
}

export function filterData(records, searchKey, processedColumns) {
  if (!Array.isArray(records) || !searchKey) return records || [];
  const searchLower = String(searchKey).toLowerCase();
  return records.filter(record => {
    return (processedColumns || []).some(col => {
      if (col.type === 'action') return false;
      const value = getValueByPath(record, col.originalFieldPath || col.fieldName);
      return value != null && String(value).toLowerCase().includes(searchLower);
    });
  });
}

export function sortData(records, sortBy, sortDirection, processedColumns) {
  if (!Array.isArray(records) || !sortBy) return records || [];
  const data = [...records];
  const isReverse = String(sortDirection).toLowerCase() === 'desc' ? -1 : 1;
  return data.sort((a, b) => {
    const column = (processedColumns || []).find(col => (col.flatFieldName === sortBy || col.fieldName === sortBy));
    const path = column?.originalFieldPath || sortBy;
    let valueA = getValueByPath(a, path);
    let valueB = getValueByPath(b, path);
    if (valueA == null && valueB == null) return 0;
    if (valueA == null) return isReverse;
    if (valueB == null) return -isReverse;
    if (column?.isDate) {
      valueA = new Date(valueA);
      valueB = new Date(valueB);
    } else if (column?.type === 'number' || column?.type === 'currency') {
      valueA = Number(valueA);
      valueB = Number(valueB);
    } else {
      valueA = String(valueA).toLowerCase();
      valueB = String(valueB).toLowerCase();
    }
    if (valueA > valueB) return isReverse;
    if (valueA < valueB) return -isReverse;
    return 0;
  });
}

export function buildDisplayRecord(record, processedColumns) {
  if (!record) return {};
  
  const flat = {};
  
  // Always include Id
  if (record.Id) {
    flat.Id = record.Id;
  }
  
  // Process each column
  (processedColumns || []).forEach(col => {
    if (col.type === 'action') return;
    
    const originalPath = col.originalFieldPath || col.fieldName;
    const isNameField = originalPath === 'Name';
    const isRelationshipName = originalPath && originalPath.includes('.') && /\.name$/i.test(originalPath);
    
    // Get the value using the original path
    const value = getValueByPath(record, originalPath);
    const key = col.fieldName;
    
    if (key) {
      // Handle Name field - URL column needs both recordUrl and Name
      if (isNameField) {
        flat.Name = value || '';
        flat.recordUrl = record.Id ? `/${record.Id}` : '';
      }
      // Handle relationship Name fields
      else if (isRelationshipName) {
        // Store Name value in flatFieldName (used for label in URL column)
        if (col.flatFieldName) {
          flat[col.flatFieldName] = value || '';
        }
        // Store URL in fieldName (used for the URL column)
        const relationshipPrefix = originalPath.substring(0, originalPath.lastIndexOf('.'));
        const related = getValueByPath(record, relationshipPrefix);
        const relatedId = related && related.Id ? related.Id : null;
        flat[key] = relatedId ? `/${relatedId}` : '';
      }
      // Regular fields
      else {
        flat[key] = col.isDate ? formatDateDDMMMYYYY(value) : value;
      }
    }
  });
  
  return flat;
}

export function computeLastRefreshedText(lastLoadedAt, nowMs = Date.now()) {
  const loadedAt = lastLoadedAt || nowMs;
  const seconds = Math.floor((nowMs - loadedAt) / 1000);
  if (seconds < 60) {
    return 'Updated a few seconds ago';
  } else if (seconds < 3600) {
    const minutes = Math.floor(seconds / 60);
    return `Updated ${minutes} minute${minutes > 1 ? 's' : ''} ago`;
  } else {
    const hours = Math.floor(seconds / 3600);
    return `Updated ${hours} hour${hours > 1 ? 's' : ''} ago`;
  }
}

export function getHeaderSortedByText(sortBy, orderByClause, processedColumns, getFieldLabelFn) {
  if (sortBy) {
    // Try to find column by fieldName, flatFieldName, or originalFieldPath
    const column = (processedColumns || []).find(col => 
      col.fieldName === sortBy || 
      col.flatFieldName === sortBy ||
      col.originalFieldPath === sortBy
    );
    
    // If column found, use its label (this is the most reliable source)
    if (column && column.label) {
      return `Sorted by ${column.label}`;
    }
    
    // If column not found, try to derive originalPath from sortBy
    let originalPath;
    if (sortBy === 'recordUrl') {
      originalPath = 'Name';
    } else if (sortBy && sortBy.includes('__')) {
      // Convert flatFieldName back to originalPath (e.g., "ParentRecord__Name" -> "ParentRecord.Name")
      originalPath = sortBy.replace(/__/g, '.');
      // Handle URL keys for relationship fields (e.g., "ParentRecord__url" -> "ParentRecord")
      if (originalPath.endsWith('.url')) {
        originalPath = originalPath.replace('.url', '.Name');
      }
    } else {
      originalPath = sortBy;
    }
    
    // Use getFieldLabelFn to get the label (it will check columns first, then cache)
    const label = getFieldLabelFn ? getFieldLabelFn(originalPath) : originalPath;
    return label ? `Sorted by ${label}` : '';
  }
  if (!orderByClause || !String(orderByClause).trim()) return '';
  const [field] = String(orderByClause).trim().split(/\s+/);
  return `Sorted by ${getFieldLabelFn ? getFieldLabelFn(field) : field}`;
}

export function getHeaderFilteredByText(whereClause, getFieldLabelFn) {
  if (!whereClause || !String(whereClause).trim()) return '';
  const firstCondition = String(whereClause).split(/\s+(AND|OR)\s+/i)[0] || '';
  const match = firstCondition.match(/^[\s(]*([A-Za-z0-9_.]+)\s*[<>=!]/);
  const field = match && match[1] ? match[1] : firstCondition.split(/\s+/)[0];
  const cleanField = (field || '').replace(/[()]/g, '').trim();
  if (!cleanField) return '';
  // If the filter references a relationship field (e.g., RecordType.Name or Lookup__r.Name),
  // display only the parent relationship label (RecordType / Lookup) rather than "Recordtype Name".
  let label;
  if (cleanField.includes('.')) {
    // First try to resolve using provided label resolver, which mirrors Apex getFieldLabel logic (via cache)
    if (typeof getFieldLabelFn === 'function') {
      const resolved = getFieldLabelFn(cleanField);
      if (resolved && resolved !== cleanField) {
        return `Filtered by ${resolved}`;
      }
    }
    // Fallback: derive parent relationship label if not in cache
    const relationshipPrefix = cleanField.substring(0, cleanField.indexOf('.'));
    // Remove __r suffix for custom relationship names; keep original casing to preserve standard names like RecordType
    const parentOnly = relationshipPrefix.replace(/__r$/i, '');
    label = parentOnly || relationshipPrefix;
  } else {
    // Try to get label from metadata first
    label = getFieldLabelFn ? getFieldLabelFn(cleanField) : cleanField;
    // If the label still contains __c (meaning metadata didn't provide a clean label),
    // simply remove the __c suffix
    if (cleanField && cleanField.endsWith('__c')) {
      label = label.replace(/__c$/i, '');
    }
  }
  return `Filtered by ${label}`;
}

export function computeRowCount(visibleCount, filteredLength) {
  const total = filteredLength || 0;
  return Math.min(visibleCount || 0, total);
}

export function computeTableHeightPx(rowCount) {
  const rowHeight = 40;
  const headerHeight = 56;
  const padding = 24;
  const minHeight = 200;
  const maxHeight = 600;
  const bodyHeight = (rowCount || 0) * rowHeight;
  const computed = headerHeight + bodyHeight + padding;
  return Math.max(minHeight, Math.min(computed, maxHeight));
}

// Unique helpers used by the component
export function getFieldTypeByName(fieldName) {
  const lowerField = String(fieldName || '').toLowerCase();
  if (lowerField.includes('email')) return 'email';
  if (lowerField.includes('phone')) return 'phone';
  if (lowerField.includes('date') || lowerField.includes('time')) return 'date';
  if (lowerField.includes('amount') || lowerField.includes('price') || lowerField.includes('cost')) return 'currency';
  if (lowerField.includes('url') || lowerField.includes('website')) return 'url';
  if (lowerField.includes('name') && !lowerField.includes('username')) return 'text';
  return 'text';
}

export function normalizeBoolean(value) {
  if (typeof value === 'string') {
    const v = value.trim().toLowerCase();
    if (v === 'true') return true;
    if (v === 'false') return false;
    if (v === '') return true; // presence-only boolean attribute
  }
  return Boolean(value);
}

// Fetch records with robust fallback object API name resolution
export async function fetchRecordsForListView({sourceObjectApiName, fieldsToDisplay, whereClause, recordTypeId, searchKey, orderByClause, getRecordsApex}) {
  const fields = (Array.isArray(fieldsToDisplay) ? fieldsToDisplay : String(fieldsToDisplay || '')
    .split(',')
    .map(f => String(f).trim())
  ).filter(f => f && f !== 'Id').join(',');
  
  let sortBy = 'Name';
  let sortDirection = 'ASC';
  if (orderByClause) {
    const orderParts = String(orderByClause).trim().split(' ');
    sortBy = orderParts[0] || 'Name';
    sortDirection = (orderParts[1] || 'ASC').toUpperCase();
  }
  
  const candidates = (() => {
    const base = String(sourceObjectApiName || '').trim();
    const list = [base];
    const hasCustomSuffix = /__c$/i.test(base);
    if (!hasCustomSuffix && base) {
      list.push(`${base}__c`);
      const ns = 'th_dev';
      list.push(`${ns}__${base}__c`);
    }
    return Array.from(new Set(list)).filter(Boolean);
  })();
  
  let records = [];
  let resolvedObjectApiName = sourceObjectApiName;
  for (const obj of candidates) {
    const result = await getRecordsApex({ objectApiName: obj, fields,
      whereClause: buildWhereClauseWithRecordType(whereClause, recordTypeId),
      searchTerm: searchKey || null,
      searchFields: getSearchableFieldsFromFields(fieldsToDisplay),
      sortBy, sortDirection, limitRecords: 10000
    });
    if (Array.isArray(result) && result.length > 0) {
      records = result;
      resolvedObjectApiName = obj;
      break;
    }
  }
  return { records: records || [], resolvedObjectApiName };
}