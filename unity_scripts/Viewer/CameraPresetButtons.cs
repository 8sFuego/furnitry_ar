using UnityEngine;

public class CameraPresetButtons : MonoBehaviour
{
    private OrbitCameraController cam;

    void Start()
    {
        cam = FindObjectOfType<OrbitCameraController>();
    }

    public void Front() => cam.SetView(0, 10);
    public void Back() => cam.SetView(180, 10);
    public void Left() => cam.SetView(-90, 10);
    public void Right() => cam.SetView(90, 10);
    public void Top() => cam.SetView(0, 80);
    public void Bottom() => cam.SetView(0, -80);
    public void Iso() => cam.SetView(45, 30);
}
