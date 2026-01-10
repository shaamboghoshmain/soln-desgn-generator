/**
 * @description This class serves as the entry point for Flow Apex Actions.
 * It is called from Flow UI components and custom actions to invoke the 
 * User Management integration service.
 */
 public with sharing class UserManagementActions {
    
    // Service layer instance
    private UserManagementIntegrationService service = new UserManagementIntegrationService();

    /**
     * @description Attaches a user based on the provided request details
     * @param requestDto The attach request data transfer object containing user details
     * @return AttachResponseDTO The response containing the result of the attach operation
     */
    public AttachResponseDTO attachUser(AttachRequestDTO requestDto) {

        AttachResponseDTO responseDto = null;
        try{

            // attach user using the service layer
            responseDto = service.attachUser(requestDto);

        }catch(Exception e){

            Nebula.Logger.error('Error in UserManagementActions.attachUser: ' + e.getMessage(), e);
            throw e;
            
        }finally{

            Nebula.Logger.saveLog();

        }

        return responseDto;
    }

    /** HZCM-850
     * @description Detaches a user based on the provided request details
     * @param requestDto The detach request data transfer object containing user details
     * @return DetachResponseDTO The response containing the result of the detach operation
     */
    public DetachResponseDTO detachUser(DetachRequestDTO requestDto) {

        DetachResponseDTO responseDto = null;
        try{

            // detach user using the service layer
            responseDto = service.detachUser(requestDto);

        }catch(Exception e){

            Nebula.Logger.error('Error in UserManagementActions.detachUser: ' + e.getMessage(), e);
            throw e;
            
        }finally{

            Nebula.Logger.saveLog();

        }

        return responseDto;
    }

    /**
     * @description HZCM-935: Deactivates a user based on the provided request details
     * @param requestDto The user status request data transfer object containing user details
     * @return UserStatusResponseDTO The response containing the result of the deactivate operation
     */
    public UserStatusResponseDTO deactivateUser(UserStatusRequestDTO requestDto) {

        UserStatusResponseDTO responseDto = null;
        try{

            // deactivate user using the service layer
            responseDto = service.deactivateUser(requestDto);

        }catch(Exception e){

            Nebula.Logger.error('Error in UserManagementActions.deactivateUser: ' + e.getMessage(), e);
            throw e;
            
        }finally{

            Nebula.Logger.saveLog();

        }

        return responseDto;
    }

    /**
     * @description HZCM-935:Reactivates a user based on the provided request details
     * @param requestDto The user status request data transfer object containing user details
     * @return UserStatusResponseDTO The response containing the result of the reactivate operation
     */
    public UserStatusResponseDTO reactivateUser(UserStatusRequestDTO requestDto) {

        UserStatusResponseDTO responseDto = null;
        try{

            // reactivate user using the service layer
            responseDto = service.reactivateUser(requestDto);

        }catch(Exception e){

            Nebula.Logger.error('Error in UserManagementActions.reactivateUser: ' + e.getMessage(), e);
            throw e;
            
        }finally{

            Nebula.Logger.saveLog();

        }

        return responseDto;
    }
}