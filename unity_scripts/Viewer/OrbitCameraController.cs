using UnityEngine;

public class OrbitCameraController : MonoBehaviour
{
    public Transform target;
    public float distance = 2.5f;
    public float zoomSpeed = 1f;
    public float minDistance = 1f;
    public float maxDistance = 6f;

    public float rotationSpeed = 0.3f;
    private float yaw = 0f;
    private float pitch = 20f;

    private Vector2 lastPos;

    void LateUpdate()
    {
        if (target == null) return;

        HandleRotation();
        HandleZoom();
        ApplyCamera();
    }

    void HandleRotation()
    {
#if UNITY_EDITOR || UNITY_STANDALONE
        if (Input.GetMouseButtonDown(0))
            lastPos = Input.mousePosition;

        if (Input.GetMouseButton(0))
        {
            Vector2 delta = (Vector2)Input.mousePosition - lastPos;
            yaw += delta.x * rotationSpeed;
            pitch -= delta.y * rotationSpeed;
            pitch = Mathf.Clamp(pitch, -80f, 80f);
            lastPos = Input.mousePosition;
        }
#endif

        // TOUCH rotation
        if (Input.touchCount == 1)
        {
            Touch t = Input.GetTouch(0);
            if (t.phase == TouchPhase.Began)
                lastPos = t.position;

            if (t.phase == TouchPhase.Moved)
            {
                Vector2 delta = t.position - lastPos;
                yaw += delta.x * rotationSpeed;
                pitch -= delta.y * rotationSpeed;
                pitch = Mathf.Clamp(pitch, -80f, 80f);
                lastPos = t.position;
            }
        }
    }

    void HandleZoom()
    {
        // Mouse scroll
        float scroll = Input.GetAxis("Mouse ScrollWheel");
        distance -= scroll * zoomSpeed;
        distance = Mathf.Clamp(distance, minDistance, maxDistance);

        // Touch pinch
        if (Input.touchCount == 2)
        {
            Touch t1 = Input.GetTouch(0);
            Touch t2 = Input.GetTouch(1);

            float prevDist = (t1.position - t1.deltaPosition - (t2.position - t2.deltaPosition)).magnitude;
            float currDist = (t1.position - t2.position).magnitude;

            float diff = currDist - prevDist;
            distance -= diff * zoomSpeed * 0.01f;
            distance = Mathf.Clamp(distance, minDistance, maxDistance);
        }
    }

    void ApplyCamera()
    {
        Quaternion rot = Quaternion.Euler(pitch, yaw, 0);
        Vector3 dir = rot * Vector3.forward;

        transform.position = target.position - dir * distance;
        transform.LookAt(target.position);
    }

    public void SetView(float yawAngle, float pitchAngle, float newDistance = -1)
    {
        yaw = yawAngle;
        pitch = pitchAngle;

        if (newDistance > 0)
            distance = newDistance;

        ApplyCamera();
    }

    public void ResetView()
    {
        yaw = 0f;
        pitch = 10f;
        distance = 2.5f;
        ApplyCamera();
    }
}
