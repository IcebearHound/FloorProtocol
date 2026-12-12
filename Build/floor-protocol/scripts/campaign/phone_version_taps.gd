extends RefCounted
## Event-based spam threshold, adapted from SecretInteractionSpamTracker.
signal secret_spam_triggered
var interaction_count=0
var last_interaction=-10000
func interact(now: int):
	if now-last_interaction>1500: interaction_count=0
	last_interaction=now; interaction_count+=1
	if interaction_count>=5:
		interaction_count=0; secret_spam_triggered.emit()
func reset(): interaction_count=0; last_interaction=-10000
