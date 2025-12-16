using UnityEngine;
using UnityEngine.XR.ARFoundation;

public class ARSessionAutoReset : MonoBehaviour
{
    void OnEnable()
    {
        var session = FindObjectOfType<ARSession>();
        if (session != null)
        {
            session.Reset();
            Debug.Log("ARSession was reset on scene load");
        }
    }
}
