using UnityEngine;

public class FlutterBridge : MonoBehaviour
{
    void Start()
    {
        Debug.Log("FlutterBridge ready.");
        SendToFlutter.Send("unity_ready");
    }

    // This is called FROM Flutter
    public void MessageFromFlutter(string message)
    {
        Debug.Log("Flutter -> Unity: " + message);

        // reply to Flutter
        SendToFlutter.Send("received: " + message);
    }
}
