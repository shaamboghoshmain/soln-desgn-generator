/**
 * @description Abstract base class for Data Transfer Objects (DTOs)
 * Provides common functionality for storing key-value pairs and handler class information
 */
public abstract class BaseDTO {
    private Map<String, Object> values;
    private String handlerClassName;
    private static final String KEY_CORRELATION_ID = 'correlationId';

    /**
     * @description Constructor to initialize the values map
     */
    public BaseDTO() {
        this.values = new Map<String, Object>();
    }

    /**
     * @description Adds a key-value pair to the values map
     * @param key The key to store the value under
     * @param value The value to store
     */
    public void addValue(String key, Object value) {
        this.values.put(key, value);
    }

    /**
     * @description Retrieves a value from the values map based on the key
     * @param key The key to retrieve the value for
     * @return Object The value associated with the key, or null if not found
     */
    public Object getValue(String key) {
        return this.values.get(key);
    }

    /**
     * @description Sets the handler class name
     * @param handlerClassName The name of the handler class
     */
    public void setHandlerClass(String handlerClassName) {
        this.handlerClassName = handlerClassName;
    }

    /**
     * @description Gets the handler class name
     * @return String The name of the handler class
     */
    public String getHandlerClass() {
        return this.handlerClassName;
    }

    /**
     * @description Gets the values map
     * @return Map<String, Object> The values map
     */
    public Map<String, Object> getValues() {
        return this.values;
    }

    /**
     * @description Gets the correlation id
     * @return String The correlation id
     */
    public String getCorrelationId() {
        return (String) getValue(KEY_CORRELATION_ID);
    }
    
    /**
     * @description Sets the correlation id
     * @param correlationId The correlation id to set
     */
    public void setCorrelationId(String correlationId) {
        addValue(KEY_CORRELATION_ID, correlationId);
    }

    /**
     * @description Validates that all mandatory fields are present
     */
    public abstract void validateMandatoryFields();
}