using UnityEngine;

[RequireComponent(typeof(CharacterController))]
public class MobilePlayerController : MonoBehaviour
{
    [SerializeField] private float moveSpeed = 4.2f;
    [SerializeField] private float lookSensitivity = 0.14f;
    [SerializeField] private float jumpHeight = 1.15f;

    private CharacterController controller;
    private Transform playerCamera;
    private float verticalVelocity;
    private float pitch;
    private Vector2 moveInput;
    private bool jumpRequested;
    private int moveFinger = -1;
    private int lookFinger = -1;
    private Vector2 moveOrigin;
    private Vector2 lookPrevious;
    private const float Gravity = -22f;

    private void Awake()
    {
        controller = GetComponent<CharacterController>();
        playerCamera = GetComponentInChildren<Camera>().transform;
    }

    private void Update()
    {
        ReadInput();
        MovePlayer();
    }

    private void ReadInput()
    {
        moveInput = new Vector2(Input.GetAxisRaw("Horizontal"), Input.GetAxisRaw("Vertical"));
        if (moveInput.sqrMagnitude > 1f) moveInput.Normalize();
        if (Input.GetKeyDown(KeyCode.Space)) jumpRequested = true;

        for (int i = 0; i < Input.touchCount; i++)
        {
            Touch touch = Input.GetTouch(i);
            Vector2 p = touch.position;

            if (touch.phase == TouchPhase.Began)
            {
                if (p.x < Screen.width * 0.48f && moveFinger == -1)
                {
                    moveFinger = touch.fingerId;
                    moveOrigin = p;
                }
                else if (p.x >= Screen.width * 0.48f && lookFinger == -1)
                {
                    lookFinger = touch.fingerId;
                    lookPrevious = p;
                }
            }

            if (touch.fingerId == moveFinger)
            {
                if (touch.phase == TouchPhase.Moved || touch.phase == TouchPhase.Stationary)
                {
                    Vector2 delta = (p - moveOrigin) / 85f;
                    moveInput = Vector2.ClampMagnitude(delta, 1f);
                }
                if (touch.phase == TouchPhase.Ended || touch.phase == TouchPhase.Canceled)
                {
                    moveFinger = -1;
                    moveInput = Vector2.zero;
                }
            }

            if (touch.fingerId == lookFinger)
            {
                if (touch.phase == TouchPhase.Moved)
                {
                    Vector2 delta = p - lookPrevious;
                    transform.Rotate(Vector3.up, delta.x * lookSensitivity, Space.World);
                    pitch = Mathf.Clamp(pitch - delta.y * lookSensitivity, -78f, 78f);
                    playerCamera.localRotation = Quaternion.Euler(pitch, 0f, 0f);
                    lookPrevious = p;
                }
                if (touch.phase == TouchPhase.Ended || touch.phase == TouchPhase.Canceled)
                    lookFinger = -1;
            }
        }
    }

    private void MovePlayer()
    {
        Vector3 direction = transform.right * moveInput.x + transform.forward * moveInput.y;
        if (controller.isGrounded && verticalVelocity < 0f) verticalVelocity = -2f;
        if (jumpRequested && controller.isGrounded) verticalVelocity = Mathf.Sqrt(jumpHeight * -2f * Gravity);
        jumpRequested = false;
        verticalVelocity += Gravity * Time.deltaTime;
        controller.Move((direction * moveSpeed + Vector3.up * verticalVelocity) * Time.deltaTime);
    }

    private void OnGUI()
    {
        if (Application.isMobilePlatform)
        {
            float s = Mathf.Min(Screen.width, Screen.height) * 0.13f;
            Rect baseRect = new Rect(24f, Screen.height - s - 28f, s, s);
            GUI.color = new Color(1f, 1f, 1f, 0.22f);
            GUI.Box(baseRect, "");
            GUI.color = Color.white;
            GUI.Label(new Rect(baseRect.x + s * 0.25f, baseRect.y + s * 0.32f, s, s), "MOVE");
            Rect jumpRect = new Rect(Screen.width - s - 28f, Screen.height - s - 28f, s, s);
            if (GUI.Button(jumpRect, "JUMP")) jumpRequested = true;
            GUI.Label(new Rect(Screen.width * 0.57f, 18f, Screen.width * 0.38f, 30f), "DRAG RIGHT SIDE TO LOOK");
        }
    }
}
