using UnityEngine;
using UnityEngine.XR.ARFoundation;

public class ARSessionResetter : MonoBehaviour
{
    private ARSession arSession;

    void Awake()
    {
        arSession = GetComponent<ARSession>();
        if (arSession == null)
            arSession = FindObjectOfType<ARSession>();
    }

    void OnEnable()
    {
        if (arSession != null)
        {
            arSession.Reset();
            Debug.Log("ARSession Reset triggered.");
        }
        else
        {
            Debug.LogWarning("ARSessionResetter: No ARSession found to reset.");
        }
    }
}
